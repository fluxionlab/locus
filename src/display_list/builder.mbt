///|
priv struct MutableBuildStats {
  mut visited_nodes : Int32
  mut culled_subtrees : Int32
}

///|
priv enum ClipPushOutcome {
  NoClip
  PushedClip
  CollapsedEmptyClip
}

///|
fn intersects_any(rect : @math.Rect, damage_rects : Array[@math.Rect]) -> Bool {
  if rect.is_empty() {
    return false
  }
  for i = 0; i < damage_rects.length(); i = i + 1 {
    if rect.intersects(damage_rects[i]) {
      return true
    }
  }
  false
}

///|
fn truncate_ops(ops : Array[RenderOp], target_len : Int32) -> Unit {
  while ops.length() > target_len {
    ignore(ops.pop())
  }
}

///|
/// Maps a node-local rectangle into world space under a translation-only
/// `w_self`, snaps all four absolute edges to the physical pixel grid at
/// `snap_scale`, and maps back into node-local coordinates.
///
/// Adjacent siblings (even under fractional ancestor offsets or `1e7 px`
/// virtual scroll) share identical world edges without 1px cracks or overlap.
/// Non-translation transforms (`rotate`/`scale`/`skew`) keep exact unsnapped
/// geometry. Ultra-thin primitives that collapse to empty return `Rect::empty()`.
fn snap_local_rect(
  local_rect : @math.Rect,
  w_self : @math.Transform2D,
  snap_scale : Double?,
) -> @math.Rect {
  if local_rect.is_empty() {
    return @math.Rect::empty()
  }
  match snap_scale {
    None => local_rect
    Some(scale) => {
      if !w_self.is_translation_only() {
        return local_rect
      }
      let tx = w_self.tx()
      let ty = w_self.ty()
      let world_rect = @math.Rect::new(
        tx + local_rect.x(),
        ty + local_rect.y(),
        local_rect.width(),
        local_rect.height(),
      )
      let snapped_world = world_rect.snap_to_pixel_grid(scale)
      if snapped_world.is_empty() {
        return @math.Rect::empty()
      }
      @math.Rect::new(
        snapped_world.x() - tx,
        snapped_world.y() - ty,
        snapped_world.width(),
        snapped_world.height(),
      )
    }
  }
}

///|
fn push_node_clip(
  ops : Array[RenderOp],
  clip : @primitive.ClipShape,
  w_self : @math.Transform2D,
  snap_scale : Double?,
) -> ClipPushOutcome {
  match clip {
    @primitive.ClipShape::None => ClipPushOutcome::NoClip
    @primitive.ClipShape::Rect(r) => {
      let snapped = snap_local_rect(r, w_self, snap_scale)
      if snapped.is_empty() {
        ClipPushOutcome::CollapsedEmptyClip
      } else {
        ops.push(RenderOp::push_clip_rect(snapped))
        ClipPushOutcome::PushedClip
      }
    }
    @primitive.ClipShape::RoundedRect(rr) => {
      let snapped = snap_local_rect(rr.rect(), w_self, snap_scale)
      if snapped.is_empty() {
        ClipPushOutcome::CollapsedEmptyClip
      } else {
        ops.push(
          RenderOp::push_clip_rounded_rect(
            @math.RoundedRect::new(snapped, rr.radii()),
          ),
        )
        ClipPushOutcome::PushedClip
      }
    }
    @primitive.ClipShape::Path(path) =>
      if path.is_empty() {
        ClipPushOutcome::CollapsedEmptyClip
      } else {
        ops.push(RenderOp::push_clip_path(path))
        ClipPushOutcome::PushedClip
      }
  }
}

///|
/// Emits the node's own visual primitives in `W_self` space (before `self.clip`
/// and without child `scroll_offset`). Returns `true` iff at least one `Draw*`
/// instruction was appended.
fn emit_self_visual(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  vis : @primitive.NodeVisual,
  rect : @math.Rect,
  w_self : @math.Transform2D,
  effective_damage : Array[@math.Rect],
  snap_scale : Double?,
  ops : Array[RenderOp],
) -> Bool {
  let rendered_aabb = scene.rendered_world_aabb(node).unwrap_or(
    @math.Rect::empty(),
  )
  if !intersects_any(rendered_aabb, effective_damage) {
    return false
  }
  let before = ops.length()
  let raw_local_box = @math.Rect::from_origin_size(
    @math.Vec2::zero(),
    rect.size(),
  )
  match vis.kind() {
    @primitive.VisualKind::Container => ()
    @primitive.VisualKind::Box(bv) => {
      let box_rect = snap_local_rect(raw_local_box, w_self, snap_scale)
      if !box_rect.is_empty() {
        let radii = bv.radii()
        let rrect = @math.RoundedRect::new(box_rect, radii)
        let shadows = bv.shadows()
        // 1. Visible outer drop shadows
        for i = 0; i < shadows.length(); i = i + 1 {
          let shadow = shadows[i]
          if !shadow.inset() && shadow.is_visible() {
            ops.push(RenderOp::draw_box_shadow(rrect, shadow))
          }
        }
        // 2. Visible fill
        let fill = bv.fill()
        if fill.is_visible() {
          if radii.is_zero() {
            ops.push(RenderOp::draw_rect_fill(box_rect, fill))
          } else {
            ops.push(RenderOp::draw_rounded_rect_fill(rrect, fill))
          }
        }
        // 3. Visible inset shadows
        for i = 0; i < shadows.length(); i = i + 1 {
          let shadow = shadows[i]
          if shadow.inset() && shadow.is_visible() {
            ops.push(RenderOp::draw_box_shadow(rrect, shadow))
          }
        }
        // 4. Visible border stroke
        match bv.stroke() {
          Some(stroke) =>
            if stroke.is_visible() {
              if radii.is_zero() {
                ops.push(RenderOp::draw_rect_stroke(box_rect, stroke))
              } else {
                ops.push(RenderOp::draw_rounded_rect_stroke(rrect, stroke))
              }
            }
          None => ()
        }
      }
    }
    @primitive.VisualKind::Path(pv) => {
      let path = pv.path()
      if !path.is_empty() {
        let fill = pv.fill()
        if fill.is_visible() {
          ops.push(RenderOp::draw_path_fill(path, fill))
        }
        match pv.stroke() {
          Some(stroke) =>
            if stroke.is_visible() {
              ops.push(RenderOp::draw_path_stroke(path, stroke))
            }
          None => ()
        }
      }
    }
    @primitive.VisualKind::TextRun(tv) => {
      let text_rect = snap_local_rect(raw_local_box, w_self, snap_scale)
      if tv.is_visible() && !text_rect.is_empty() {
        match scene.shaped_text(node) {
          Some(shaped) =>
            if shaped.is_valid() {
              ops.push(
                RenderOp::draw_text_run(
                  shaped,
                  text_rect,
                  tv,
                  baseline=scene.first_baseline(node),
                ),
              )
            }
          None => ()
        }
      }
    }
    @primitive.VisualKind::Image(iv) => {
      let img_rect = snap_local_rect(raw_local_box, w_self, snap_scale)
      if iv.is_visible() && !img_rect.is_empty() {
        ops.push(
          RenderOp::draw_image(
            iv.image(),
            img_rect,
            source_rect=iv.source_rect(),
            fit=iv.fit(),
            radii=iv.radii(),
          ),
        )
      }
    }
  }
  ops.length() > before
}

///|
fn visit_node(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  effective_damage : Array[@math.Rect],
  snap_scale : Double?,
  target_plane : Int32?,
  ancestor_plane_dirty : Bool,
  ops : Array[RenderOp],
  stats : MutableBuildStats,
) -> Bool {
  // O(1) render-plane pruning before reading visual or world bounds on
  // unrelated subtrees; bypassed inside subtrees with uncommitted DIRTY_PLANE.
  match target_plane {
    Some(tp) =>
      if !ancestor_plane_dirty && !scene.subtree_may_contain_plane(node, tp) {
        stats.culled_subtrees = stats.culled_subtrees + 1
        return false
      }
    None => ()
  }
  // Unified gating across all nodes (including `scene.root()`):
  // visible, non-transparent, and intersecting subtree world AABB.
  let vis = match scene.visual(node) {
    Some(v) => v
    None => {
      stats.culled_subtrees = stats.culled_subtrees + 1
      return false
    }
  }
  let visible = scene.visible(node).unwrap_or(false)
  if !visible || vis.is_transparent() {
    stats.culled_subtrees = stats.culled_subtrees + 1
    return false
  }
  let subtree_aabb = scene.subtree_world_aabb(node).unwrap_or(
    @math.Rect::empty(),
  )
  if !intersects_any(subtree_aabb, effective_damage) {
    stats.culled_subtrees = stats.culled_subtrees + 1
    return false
  }

  stats.visited_nodes = stats.visited_nodes + 1

  let w_self = match scene.world_self_transform(node) {
    Some(t) => t
    None => {
      stats.culled_subtrees = stats.culled_subtrees + 1
      return false
    }
  }
  let w_self_inv = match w_self.inverse() {
    Some(inv) => inv
    None => {
      // Singular transform (e.g. scale(0, 0)): safely cull node & descendants.
      stats.culled_subtrees = stats.culled_subtrees + 1
      return false
    }
  }

  let rect = scene.rect(node).unwrap_or(@math.Rect::empty())
  let origin = scene.transform_origin(node).unwrap_or(@math.Vec2::zero())
  let local_transform = scene.local_transform(node).unwrap_or(
    @math.Transform2D::identity(),
  )
  let self_rel = @math.Transform2D::translate(rect.x(), rect.y()).mul(
    @math.Transform2D::around_origin(origin, local_transform),
  )

  let ops_start = ops.length()
  let pushed_transform = !self_rel.is_identity()
  if pushed_transform {
    ops.push(RenderOp::push_transform(self_rel))
  }

  let needs_layer = vis.opacity() < 1.0 ||
    vis.blend_mode() != @primitive.BlendMode::Normal
  if needs_layer {
    let local_layer_bounds = w_self_inv.transform_rect_aabb(subtree_aabb)
    ops.push(
      RenderOp::push_opacity_layer(
        vis.opacity(),
        local_layer_bounds,
        blend_mode=vis.blend_mode(),
      ),
    )
  }

  // Self visual renders in `W_self` space, before `self.clip` and without
  // child `scroll_offset`. When filtering by plane, emit self only if this
  // node's effective plane matches `target_plane` while still maintaining
  // ancestor transform/layer/clip/scroll state for descendants.
  let matches_plane = match target_plane {
    None => true
    Some(tp) => scene.effective_plane(node) == Some(tp)
  }
  let self_emitted = if matches_plane {
    emit_self_visual(
      scene, node, vis, rect, w_self, effective_damage, snap_scale, ops,
    )
  } else {
    false
  }

  let child_ancestor_plane_dirty = match target_plane {
    None => false
    Some(_) => ancestor_plane_dirty || scene.has_dirty_plane(node)
  }

  // Children render inside `self.clip` (still in `W_self`) followed by the
  // child-only scroll translation `Translate(-scroll.x, -scroll.y)`.
  let mut children_emitted = false
  if scene.child_count(node) > 0 {
    let children_clip_ok = match scene.children_clip_world_aabb(node) {
      None => true
      Some(clip_r) => intersects_any(clip_r, effective_damage)
    }
    if children_clip_ok {
      let children_ops_start = ops.length()
      match push_node_clip(ops, vis.clip(), w_self, snap_scale) {
        ClipPushOutcome::CollapsedEmptyClip =>
          stats.culled_subtrees = stats.culled_subtrees + 1
        clip_outcome => {
          let pushed_clip = match clip_outcome {
            ClipPushOutcome::PushedClip => true
            _ => false
          }
          let scroll = scene.scroll_offset(node).unwrap_or(@math.Vec2::zero())
          let pushed_scroll = !scroll.is_zero()
          if pushed_scroll {
            ops.push(
              RenderOp::push_transform(
                @math.Transform2D::translate(-scroll.x(), -scroll.y()),
              ),
            )
          }
          let ordered_children = scene.children_in_paint_order(node)
          for i = 0; i < ordered_children.length(); i = i + 1 {
            if visit_node(
              scene,
              ordered_children[i],
              effective_damage,
              snap_scale,
              target_plane,
              child_ancestor_plane_dirty,
              ops,
              stats,
            ) {
              children_emitted = true
            }
          }
          if children_emitted {
            if pushed_scroll {
              ops.push(RenderOp::pop_transform())
            }
            if pushed_clip {
              ops.push(RenderOp::pop_clip())
            }
          } else {
            truncate_ops(ops, children_ops_start)
          }
        }
      }
    } else {
      stats.culled_subtrees = stats.culled_subtrees + 1
    }
  }

  let emitted_any = self_emitted || children_emitted
  if emitted_any {
    if needs_layer {
      ops.push(RenderOp::pop_opacity_layer())
    }
    if pushed_transform {
      ops.push(RenderOp::pop_transform())
    }
  } else {
    truncate_ops(ops, ops_start)
  }
  emitted_any
}

///|
/// Builds a damage-culled 2D state-stack display frame together with traversal
/// diagnostics (`visited_nodes`, `culled_subtrees`).
///
/// Static frames (empty or containing only empty damage rectangles) return
/// `(DisplayFrame::empty(), BuildStats::zero())` in `O(1)` without visiting any
/// scene nodes.
pub fn build_display_list_with_stats(
  scene : @scene.SceneGraph,
  damage_rects : Array[@math.Rect],
  config~ : DisplayListConfig = DisplayListConfig::default(),
) -> (DisplayFrame, BuildStats) {
  let effective_damage = filter_non_empty_rects(damage_rects)
  if effective_damage.is_empty() {
    return (DisplayFrame::empty(), BuildStats::zero())
  }
  let snap_scale = config.pixel_snap_scale()
  let target_plane = config.plane()
  let pixel_snapped = match snap_scale {
    Some(_) => true
    None => false
  }
  let ops : Array[RenderOp] = []
  let stats : MutableBuildStats = { visited_nodes: 0, culled_subtrees: 0 }
  ignore(
    visit_node(
      scene,
      scene.root(),
      effective_damage,
      snap_scale,
      target_plane,
      false,
      ops,
      stats,
    ),
  )
  let frame : DisplayFrame = {
    damage_rects: effective_damage,
    ops,
    pixel_snapped,
  }
  let final_stats : BuildStats = {
    visited_nodes: stats.visited_nodes,
    culled_subtrees: stats.culled_subtrees,
  }
  (frame, final_stats)
}

///|
/// Convenience wrapper around `build_display_list_with_stats` returning only
/// the serializable `DisplayFrame`.
pub fn build_display_list(
  scene : @scene.SceneGraph,
  damage_rects : Array[@math.Rect],
  config~ : DisplayListConfig = DisplayListConfig::default(),
) -> DisplayFrame {
  build_display_list_with_stats(scene, damage_rects, config~).0
}

///|
/// Builds a damage-culled 2D state-stack display frame filtered to `plane`
/// together with traversal diagnostics (`visited_nodes`, `culled_subtrees`).
///
/// Overrides any plane set on `config` with `Some(plane)` while preserving
/// other options such as `pixel_snap_scale`.
pub fn build_display_list_with_stats_for_plane(
  scene : @scene.SceneGraph,
  plane : Int32,
  damage_rects : Array[@math.Rect],
  config~ : DisplayListConfig = DisplayListConfig::default(),
) -> (DisplayFrame, BuildStats) {
  build_display_list_with_stats(
    scene,
    damage_rects,
    config=config.with_plane(Some(plane)),
  )
}

///|
/// Convenience wrapper around `build_display_list_with_stats_for_plane`
/// returning only the serializable `DisplayFrame`.
pub fn build_display_list_for_plane(
  scene : @scene.SceneGraph,
  plane : Int32,
  damage_rects : Array[@math.Rect],
  config~ : DisplayListConfig = DisplayListConfig::default(),
) -> DisplayFrame {
  build_display_list_with_stats_for_plane(scene, plane, damage_rects, config~).0
}
