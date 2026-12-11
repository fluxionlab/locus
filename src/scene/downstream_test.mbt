///|
/// Pure black-box simulation of Q-05 (`src/input/`) hit-testing consuming ONLY
/// `SceneGraph`'s public read-only API.
fn simulate_q05_hit_test(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  world_pt : @math.Vec2,
) -> (@math.SceneNodeId, @math.Vec2)? {
  if !scene.visible(node).unwrap_or(false) {
    return None
  }
  let vis = match scene.visual(node) {
    None => return None
    Some(v) => v
  }
  let pe = vis.pointer_events()
  if !pe.tests_self() && !pe.tests_children() {
    return None
  }
  let local_pt = match scene.world_to_local_point(node, world_pt) {
    None => return None // singular transform safely skipped
    Some(p) => p
  }
  // Clip gate in node's W_self local space BEFORE descending into children.
  if !vis.clip().contains_local_point(local_pt) {
    return None
  }
  // Descend children in reverse paint order (highest z_index / latest child first).
  if pe.tests_children() {
    let ordered = scene.children_in_paint_order(node)
    let mut i = ordered.length() - 1
    while i >= 0 {
      match simulate_q05_hit_test(scene, ordered[i], world_pt) {
        Some(hit) => return Some(hit)
        None => ()
      }
      i = i - 1
    }
  }
  // Narrow-phase self hit test.
  if pe.tests_self() {
    let sz = scene.size(node).unwrap_or(@math.Size::zero())
    let hit_self = match vis.kind() {
      Container => false
      Box(bv) => bv.contains_local_point(sz, local_pt)
      Path(pv) => pv.contains_local_point(local_pt)
      TextRun(tv) =>
        tv.is_visible() &&
        @math.Rect::from_origin_size(@math.Vec2::zero(), sz).contains_point(
          local_pt,
        )
      Image(iv) => iv.contains_local_point(sz, local_pt)
    }
    if hit_self {
      return Some((node, local_pt))
    }
  }
  None
}

///|
/// Computes LCA-based Hover (leave_chain, enter_chain) from two root paths.
fn compute_lca_hover_diff(
  old_path : Array[@math.SceneNodeId],
  new_path : Array[@math.SceneNodeId],
) -> (Array[@math.SceneNodeId], Array[@math.SceneNodeId]) {
  let min_len = if old_path.length() < new_path.length() {
    old_path.length()
  } else {
    new_path.length()
  }
  let mut lca = 0
  while lca < min_len && old_path[lca] == new_path[lca] {
    lca = lca + 1
  }
  let leaves : Array[@math.SceneNodeId] = []
  let mut i = old_path.length() - 1
  while i >= lca {
    leaves.push(old_path[i])
    i = i - 1
  }
  let enters : Array[@math.SceneNodeId] = []
  for j = lca; j < new_path.length(); j = j + 1 {
    enters.push(new_path[j])
  }
  (leaves, enters)
}

///|
fn rect_intersects_any(r : @math.Rect, rects : Array[@math.Rect]) -> Bool {
  if r.is_empty() {
    return false
  }
  for i = 0; i < rects.length(); i = i + 1 {
    if r.intersects(rects[i]) {
      return true
    }
  }
  false
}

///|
/// Pure black-box simulation of Q-06 (`src/display_list/`) damage-culled render
/// traversal consuming ONLY `SceneGraph`'s public read-only API.
fn simulate_q06_walk(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  damage_rects : Array[@math.Rect],
  visited : Ref[Int32],
  drawn_nodes : Array[@math.SceneNodeId],
  drawn_texts : Array[(@primitive.ShapedTextId, Double?)],
  drawn_images : Array[@primitive.ImageId],
  stack_balance : Ref[Int32],
) -> Unit {
  if !scene.visible(node).unwrap_or(false) {
    return
  }
  // Subtree damage culling via frame-latched subtree_world_aabb (always allow root).
  if node != scene.root() {
    let sub_aabb = scene.subtree_world_aabb(node).unwrap_or(@math.Rect::empty())
    if !rect_intersects_any(sub_aabb, damage_rects) {
      return
    }
  }
  visited.val = visited.val + 1
  let vis = match scene.visual(node) {
    None => return
    Some(v) => v
  }
  let _w_self = scene.world_self_transform(node)
  let has_opacity_layer = vis.opacity() < 1.0 && vis.opacity() > 0.0
  let has_clip = !vis.clip().is_none()

  stack_balance.val = stack_balance.val + 1 // PushTransform
  if has_opacity_layer {
    stack_balance.val = stack_balance.val + 1 // PushOpacityLayer
  }
  if has_clip {
    stack_balance.val = stack_balance.val + 1 // PushClip
  }

  let self_aabb = scene.rendered_world_aabb(node).unwrap_or(@math.Rect::empty())
  if rect_intersects_any(self_aabb, damage_rects) {
    drawn_nodes.push(node)
    match vis.kind() {
      TextRun(_) => {
        let st = scene
          .shaped_text(node)
          .unwrap_or(@primitive.ShapedTextId::none())
        let fb = scene.first_baseline(node)
        drawn_texts.push((st, fb))
      }
      Image(iv) => drawn_images.push(iv.image())
      _ => ()
    }
  }

  let ordered = scene.children_in_paint_order(node)
  for i = 0; i < ordered.length(); i = i + 1 {
    simulate_q06_walk(
      scene,
      ordered[i],
      damage_rects,
      visited,
      drawn_nodes,
      drawn_texts,
      drawn_images,
      stack_balance,
    )
  }

  if has_clip {
    stack_balance.val = stack_balance.val - 1 // PopClip
  }
  if has_opacity_layer {
    stack_balance.val = stack_balance.val - 1 // PopOpacityLayer
  }
  stack_balance.val = stack_balance.val - 1 // PopTransform
}

///|
test "downstream Q-05 (src/input/) black-box consumption: rounded clip scroll, z_index, PointerEvents, LCA hover, IME" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Rounded-rect clipping scroll container at (100, 100, 200, 200), corner radius 40.
  let clip_rrect = @math.RoundedRect::uniform(
    @math.Rect::new(0.0, 0.0, 200.0, 200.0),
    40.0,
  )
  let scroller = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(
        @math.Color::from_rgb8(240, 240, 240),
        radii=@math.CornerRadii::uniform(40.0),
      ),
      clip=@primitive.ClipShape::rounded_rect(clip_rrect),
    ),
    rect=@math.Rect::new(100.0, 100.0, 200.0, 200.0),
    scroll_offset=@math.Vec2::new(0.0, 60.0),
  )
  assert_true(scene.append_child(root, scroller))

  // Child scrolled into top-left rounded corner chamfer (local y=60 -> scrolled y=0).
  let item_top = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(10, 100, 200)),
    ),
    rect=@math.Rect::new(0.0, 60.0, 120.0, 60.0),
    z_index=1,
  )
  // Higher z_index sibling overlapping item_top.
  let item_high_z = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 50, 50)),
    ),
    rect=@math.Rect::new(40.0, 80.0, 80.0, 60.0),
    z_index=10,
  )
  // BoxNone overlay covers everything above item_high_z, passing hits through except its own child.
  let overlay = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(0, 0, 0)),
      pointer_events=@primitive.PointerEvents::BoxNone,
    ),
    rect=@math.Rect::new(0.0, 60.0, 200.0, 200.0),
    z_index=50,
  )
  let overlay_badge = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(0, 200, 0)),
    ),
    rect=@math.Rect::new(140.0, 20.0, 40.0, 40.0),
  )
  // Singular node should be skipped cleanly without NaN.
  let singular = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(1, 1, 1)),
    ),
    rect=@math.Rect::new(50.0, 80.0, 50.0, 50.0),
    local_transform=@math.Transform2D::scale(0.0, 0.0),
    z_index=99,
  )
  // Text child inside scroller for IME local_to_world_rect verification.
  let text_input = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(@math.Color::black()),
    ),
    rect=@math.Rect::new(20.0, 160.0, 140.0, 30.0),
  )

  assert_true(scene.append_child(scroller, item_top))
  assert_true(scene.append_child(scroller, item_high_z))
  assert_true(scene.append_child(scroller, overlay))
  assert_true(scene.append_child(overlay, overlay_badge))
  assert_true(scene.append_child(scroller, singular))
  assert_true(scene.append_child(scroller, text_input))
  ignore(scene.flush_frame())

  // 1. Point in rounded corner chamfer (world (102, 102) -> scroller local (2, 2), outside r=40 chamfer) MUST MISS!
  assert_eq(
    simulate_q05_hit_test(scene, root, @math.Vec2::new(102.0, 102.0)),
    None,
  )

  // 2. Point inside overlap (world (160, 140)) passes through BoxNone overlay and singular node, hits item_high_z!
  // item_high_z world origin = (100+40, 100-60+80) = (140, 120) -> local (20, 20).
  assert_eq(
    simulate_q05_hit_test(scene, root, @math.Vec2::new(160.0, 140.0)),
    Some((item_high_z, @math.Vec2::new(20.0, 20.0))),
  )

  // 3. Point on BoxNone overlay's child badge (world (250, 130)):
  // overlay origin = (100, 100), badge origin = (240, 120) -> local (10, 10).
  assert_eq(
    simulate_q05_hit_test(scene, root, @math.Vec2::new(250.0, 130.0)),
    Some((overlay_badge, @math.Vec2::new(10.0, 10.0))),
  )

  // 4. Ancestors bubbling chain & LCA hover diff between item_high_z and overlay_badge.
  assert_eq(scene.ancestors(overlay_badge), [overlay, scroller, root])
  let old_path = scene.path_from_root(item_high_z)
  let new_path = scene.path_from_root(overlay_badge)
  let (leaves, enters) = compute_lca_hover_diff(old_path, new_path)
  assert_eq(leaves, [item_high_z])
  assert_eq(enters, [overlay, overlay_badge])

  // 5. IME caret local_to_world_rect accounts for scroller scroll_offset (0, 60).
  // text_input world origin = (120, 200); local caret (15, 4, 2, 18) -> world (135, 204, 2, 18).
  assert_eq(
    scene.local_to_world_rect(text_input, @math.Rect::new(15.0, 4.0, 2.0, 18.0)),
    Some(@math.Rect::new(135.0, 204.0, 2.0, 18.0)),
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "downstream Q-06 (src/display_list/) black-box consumption: static zero-op, subtree culling, paint order, opacity/clip stack, text/image seams" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Left panel: opacity group + clip + Box + TextRun + Image.
  let left_panel = scene.create_node(
    visual=@primitive.NodeVisual::container(
      opacity=0.75,
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 300.0, 300.0)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 300.0, 300.0),
  )
  let bg = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(245, 245, 245)),
    ),
    rect=@math.Rect::new(10.0, 10.0, 200.0, 120.0),
    z_index=-1,
  )
  let label = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(@math.Color::black()),
    ),
    z_index=5,
  )
  let st_label = @primitive.ShapedTextId::from_raw(777)
  assert_true(
    scene.apply_layout(
      label,
      @math.Rect::new(20.0, 20.0, 160.0, 24.0),
      first_baseline=Some(18.0),
      shaped_text=st_label,
    ),
  )
  let img_id = @primitive.ImageId::from_raw(555)
  let icon = scene.create_node(
    visual=@primitive.NodeVisual::from_image(
      @primitive.ImageVisual::new(img_id),
    ),
    rect=@math.Rect::new(20.0, 60.0, 48.0, 48.0),
    z_index=2,
  )

  assert_true(scene.append_child(root, left_panel))
  // Insert out of z_index order to confirm forward paint order sorting.
  assert_true(scene.append_child(left_panel, label))
  assert_true(scene.append_child(left_panel, icon))
  assert_true(scene.append_child(left_panel, bg))

  // Distant right panel with 50 children at x=2000 (must be pruned when left_panel updates).
  let right_panel = scene.create_node(
    rect=@math.Rect::new(2000.0, 0.0, 400.0, 400.0),
  )
  assert_true(scene.append_child(root, right_panel))
  for i = 0; i < 50; i = i + 1 {
    let row = scene.create_node(
      visual=@primitive.NodeVisual::from_box(
        @primitive.BoxVisual::solid(@math.Color::from_rgb8(100, 100, 100)),
      ),
      rect=@math.Rect::new(0.0, i.to_double() * 8.0, 100.0, 6.0),
    )
    assert_true(scene.append_child(right_panel, row))
  }

  // Initial commit.
  let initial_dmg = scene.flush_frame()
  assert_true(!initial_dmg.is_empty())

  // 1. Static frame -> 0 damage rects -> O(1) 0 visited nodes.
  let static_dmg = scene.flush_frame()
  assert_eq(static_dmg, [])

  // 2. Group opacity mutation on Container `left_panel` damages its entire subtree_world_aabb,
  //    culls all 50 nodes in `right_panel`, preserves balanced Push/Pop stack, emits forward paint order,
  //    and reads ShapedTextId/first_baseline/ImageId directly from SceneGraph.
  assert_true(
    scene.set_visual(
      left_panel,
      @primitive.NodeVisual::container(
        opacity=0.5,
        clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 300.0, 300.0)),
      ),
    ),
  )
  let dmg = scene.flush_frame()
  assert_eq(dmg, [@math.Rect::new(10.0, 10.0, 200.0, 120.0)])

  let visited = Ref(0)
  let drawn_nodes : Array[@math.SceneNodeId] = []
  let drawn_texts : Array[(@primitive.ShapedTextId, Double?)] = []
  let drawn_images : Array[@primitive.ImageId] = []
  let stack_balance = Ref(0)
  simulate_q06_walk(
    scene, root, dmg, visited, drawn_nodes, drawn_texts, drawn_images, stack_balance,
  )

  // Only root + left_panel + bg + icon + label = 5 visited (all 50 right_panel children pruned!).
  assert_eq(visited.val, 5)
  assert_eq(stack_balance.val, 0)
  // Strict ascending paint order: bg (-1), icon (2), label (5).
  assert_eq(drawn_nodes, [bg, icon, label])
  assert_eq(drawn_texts, [(st_label, Some(18.0))])
  assert_eq(drawn_images, [img_id])

  // Verify world clip accessors are non-ambiguous for Q-06 layer bounds.
  assert_eq(scene.ancestor_clip_world_aabb(left_panel), None)
  assert_eq(
    scene.self_clip_world_aabb(left_panel),
    Some(@math.Rect::new(0.0, 0.0, 300.0, 300.0)),
  )
  assert_eq(
    scene.children_clip_world_aabb(left_panel),
    Some(@math.Rect::new(0.0, 0.0, 300.0, 300.0)),
  )
  assert_eq(
    scene.ancestor_clip_world_aabb(label),
    Some(@math.Rect::new(0.0, 0.0, 300.0, 300.0)),
  )

  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [st_label])
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
