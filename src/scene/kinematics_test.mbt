///|
fn approx_eq(a : Double, b : Double, eps? : Double = 1.0e-6) -> Bool {
  (a - b).abs() <= eps
}

///|
fn rect_approx_eq(
  a : @math.Rect,
  b : @math.Rect,
  eps? : Double = 1.0e-6,
) -> Bool {
  if a.is_empty() && b.is_empty() {
    return true
  }
  approx_eq(a.x(), b.x(), eps~) &&
  approx_eq(a.y(), b.y(), eps~) &&
  approx_eq(a.width(), b.width(), eps~) &&
  approx_eq(a.height(), b.height(), eps~)
}

///|
fn damage_covers(damage : Array[@math.Rect], target : @math.Rect) -> Bool {
  if target.is_empty() {
    return true
  }
  for i = 0; i < damage.length(); i = i + 1 {
    if damage[i].contains_rect(target) {
      return true
    }
  }
  false
}

///|
fn red_box() -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(@math.Color::from_rgb8(220, 40, 40)),
  )
}

///|
fn blue_box() -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(@math.Color::from_rgb8(40, 90, 220)),
  )
}

///|
test "dual-matrix kinematics (W_self vs W_children), scroll separation, and IME local_to_world_rect" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Scroll container at (100, 50) sized 200x150 with background, drop shadow, and clip rect.
  let shadow = @primitive.BoxShadow::new(
    @math.Vec2::new(4.0, 6.0),
    0.0,
    2.0,
    @math.Color::from_rgba8(0, 0, 0, 128),
  )
  let scroll_visual = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(
      @math.Color::from_rgb8(240, 240, 240),
      shadows=[shadow],
    ),
    clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 200.0, 150.0)),
  )
  let scroller = scene.create_node(
    visual=scroll_visual,
    rect=@math.Rect::new(100.0, 50.0, 200.0, 150.0),
  )
  let child = scene.create_node(
    visual=blue_box(),
    rect=@math.Rect::new(20.0, 30.0, 40.0, 20.0),
  )
  assert_true(scene.append_child(root, scroller))
  assert_true(scene.append_child(scroller, child))

  let dmg1 = scene.flush_frame()
  assert_true(dmg1.length() > 0)
  assert_true(scene.validate_spatial_invariants())

  // Scroller's own outer drop shadow is NOT truncated by its own clip!
  // Box local (0,0,200,150) + shadow offset(4,6) spread(2) => local_ink = (0,0,206,158)
  // World ink = (100, 50, 206, 158).
  let expected_scroller_ink = @math.Rect::new(100.0, 50.0, 206.0, 158.0)
  let expected_scroller_clip = @math.Rect::new(100.0, 50.0, 200.0, 150.0)
  assert_eq(scene.rendered_world_aabb(scroller), Some(expected_scroller_ink))
  assert_eq(scene.self_clip_world_aabb(scroller), Some(expected_scroller_clip))
  assert_eq(
    scene.children_clip_world_aabb(scroller),
    Some(expected_scroller_clip),
  )
  assert_eq(scene.ancestor_clip_world_aabb(scroller), None)
  assert_eq(scene.ancestor_clip_world_aabb(child), Some(expected_scroller_clip))
  assert_eq(
    scene.rendered_world_aabb(child),
    Some(@math.Rect::new(120.0, 80.0, 40.0, 20.0)),
  )

  // Now scroll by (10, 25): scroller W_self, self_clip, and rendered_world_aabb MUST NOT move
  // and MUST NOT emit false self damage; child & IME caret MUST shift by (-10, -25).
  assert_true(scene.set_scroll_offset(scroller, @math.Vec2::new(10.0, 25.0)))

  // Mid-frame (before flush_frame): live queries already reflect new scroll,
  // while frame-latched rendered_world_aabb stays locked to Frame 1!
  let caret_local = @math.Rect::new(5.0, 2.0, 2.0, 14.0)
  assert_eq(
    scene.local_to_world_rect(child, caret_local),
    Some(@math.Rect::new(115.0, 57.0, 2.0, 14.0)),
  )
  assert_eq(
    scene.rendered_world_aabb(child),
    Some(@math.Rect::new(120.0, 80.0, 40.0, 20.0)),
  )

  let dmg2 = scene.flush_frame()
  assert_eq(scene.rendered_world_aabb(scroller), Some(expected_scroller_ink))
  assert_eq(scene.self_clip_world_aabb(scroller), Some(expected_scroller_clip))
  assert_eq(
    scene.world_self_transform(scroller),
    Some(@math.Transform2D::translate(100.0, 50.0)),
  )
  assert_eq(
    scene.world_children_transform(scroller),
    Some(@math.Transform2D::translate(90.0, 25.0)),
  )
  assert_eq(
    scene.rendered_world_aabb(child),
    Some(@math.Rect::new(110.0, 55.0, 40.0, 20.0)),
  )
  assert_eq(
    scene.local_to_world_point(child, @math.Vec2::new(0.0, 0.0)),
    Some(@math.Vec2::new(110.0, 55.0)),
  )
  assert_eq(
    scene.world_to_local_point(child, @math.Vec2::new(115.0, 60.0)),
    Some(@math.Vec2::new(5.0, 5.0)),
  )
  assert_eq(
    scene.local_to_world_rect(child, caret_local),
    Some(@math.Rect::new(115.0, 57.0, 2.0, 14.0)),
  )

  // Damage must cover child old & new bounds, and MUST NOT include scroller's distant corner (290, 190).
  assert_true(damage_covers(dmg2, @math.Rect::new(120.0, 80.0, 40.0, 20.0)))
  assert_true(damage_covers(dmg2, @math.Rect::new(110.0, 55.0, 40.0, 20.0)))
  for i = 0; i < dmg2.length(); i = i + 1 {
    assert_false(dmg2[i].contains_point(@math.Vec2::new(290.0, 190.0)))
  }

  // Scroll child completely out of clip box -> child rendered_world_aabb becomes empty & removed from SpatialIndex.
  assert_true(scene.set_scroll_offset(scroller, @math.Vec2::new(10.0, 200.0)))
  let dmg3 = scene.flush_frame()
  assert_eq(scene.rendered_world_aabb(child), Some(@math.Rect::empty()))
  assert_eq(scene.spatial_index_count(), 1)
  assert_true(damage_covers(dmg3, @math.Rect::new(110.0, 55.0, 40.0, 20.0)))

  // Static frame outputs empty damage and 0 recomputed nodes.
  assert_false(scene.is_dirty())
  assert_eq(scene.flush_frame(), [])
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "transform_origin rotation composition and singularity-safe world_to_local_point" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Rotate 90 degrees clockwise around center (50, 50) of a box at (100, 200, 100, 100).
  let half_pi = @core_math.PI / 2.0
  let n = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(100.0, 200.0, 100.0, 100.0),
    transform_origin=@math.Vec2::new(50.0, 50.0),
    local_transform=@math.Transform2D::rotate(half_pi),
  )
  assert_true(scene.append_child(root, n))
  ignore(scene.flush_frame())

  // Center (50, 50) maps to world (150, 250).
  let center_w = scene
    .local_to_world_point(n, @math.Vec2::new(50.0, 50.0))
    .unwrap()
  assert_true(approx_eq(center_w.x(), 150.0))
  assert_true(approx_eq(center_w.y(), 250.0))
  // Local (100, 50) rotated +90 deg around (50, 50) -> (50, 100) -> world (150, 300).
  let right_w = scene
    .local_to_world_point(n, @math.Vec2::new(100.0, 50.0))
    .unwrap()
  assert_true(approx_eq(right_w.x(), 150.0))
  assert_true(approx_eq(right_w.y(), 300.0))
  // Round-trip inverse.
  let roundtrip = scene.world_to_local_point(n, right_w).unwrap()
  assert_true(approx_eq(roundtrip.x(), 100.0))
  assert_true(approx_eq(roundtrip.y(), 50.0))

  // In-place 90-degree rotation of a square keeps identical AABB but MUST emit damage!
  assert_true(
    scene.set_local_transform(n, @math.Transform2D::rotate(@core_math.PI)),
  )
  let dmg_rot = scene.flush_frame()
  assert_eq(dmg_rot.length(), 1)
  assert_true(
    rect_approx_eq(dmg_rot[0], @math.Rect::new(100.0, 200.0, 100.0, 100.0)),
  )

  // Singular transforms: world_to_local_point returns None, never NaN/Infinity.
  assert_true(scene.set_local_transform(n, @math.Transform2D::scale(0.0, 1.0)))
  assert_eq(scene.world_to_local_point(n, @math.Vec2::new(150.0, 250.0)), None)
  let dmg_sing = scene.flush_frame()
  assert_eq(scene.world_to_local_point(n, @math.Vec2::new(150.0, 250.0)), None)
  assert_eq(
    scene.local_to_world_rect(n, @math.Rect::new(0.0, 0.0, 10.0, 10.0)),
    Some(@math.Rect::empty()),
  )
  assert_eq(scene.rendered_world_aabb(n), Some(@math.Rect::empty()))
  assert_eq(scene.spatial_index_count(), 0)
  // Old rendered box must have been damaged on collapse!
  assert_true(
    damage_covers(dmg_sing, @math.Rect::new(100.0, 200.0, 100.0, 100.0)),
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "zero-ghost-pixel frame latching across multi-move, shadow change, detach/reattach, and unmount" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let shadow1 = @primitive.BoxShadow::new(
    @math.Vec2::new(0.0, 0.0),
    0.0,
    5.0,
    @math.Color::black(),
  )
  let n = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(255, 0, 0), shadows=[
        shadow1,
      ]),
    ),
    rect=@math.Rect::new(20.0, 20.0, 40.0, 40.0),
  )
  assert_true(scene.append_child(root, n))
  ignore(scene.flush_frame())

  // Frame 1 latched bounds: (15, 15, 50, 50).
  let frame1_aabb = @math.Rect::new(15.0, 15.0, 50.0, 50.0)
  assert_eq(scene.rendered_world_aabb(n), Some(frame1_aabb))

  // Mid-frame: move multiple times and expand shadow WITHOUT calling flush_frame.
  assert_true(scene.set_rect(n, @math.Rect::new(200.0, 200.0, 40.0, 40.0)))
  assert_true(scene.set_rect(n, @math.Rect::new(500.0, 100.0, 40.0, 40.0)))
  let shadow2 = @primitive.BoxShadow::new(
    @math.Vec2::new(0.0, 0.0),
    0.0,
    10.0,
    @math.Color::black(),
  )
  assert_true(
    scene.set_visual(
      n,
      @primitive.NodeVisual::from_box(
        @primitive.BoxVisual::solid(@math.Color::from_rgb8(0, 255, 0), shadows=[
          shadow2,
        ]),
      ),
    ),
  )
  // Latched rendered_world_aabb MUST still equal frame1_aabb!
  assert_eq(scene.rendered_world_aabb(n), Some(frame1_aabb))

  let dmg2 = scene.flush_frame()
  let frame2_aabb = @math.Rect::new(490.0, 90.0, 60.0, 60.0)
  assert_eq(scene.rendered_world_aabb(n), Some(frame2_aabb))
  assert_true(damage_covers(dmg2, frame1_aabb))
  assert_true(damage_covers(dmg2, frame2_aabb))

  // Same-frame detach + move + re-attach merges directly into old -> new transition.
  assert_true(scene.remove_child(root, n))
  // Live query immediately reflects detachment while latched AABB remains frame2_aabb.
  assert_false(scene.is_effectively_visible(n))
  assert_eq(scene.rendered_world_aabb(n), Some(frame2_aabb))
  assert_true(scene.set_rect(n, @math.Rect::new(800.0, 300.0, 40.0, 40.0)))
  assert_true(scene.append_child(root, n))
  assert_true(scene.is_effectively_visible(n))

  let dmg3 = scene.flush_frame()
  let frame3_aabb = @math.Rect::new(790.0, 290.0, 60.0, 60.0)
  assert_eq(scene.rendered_world_aabb(n), Some(frame3_aabb))
  assert_true(damage_covers(dmg3, frame2_aabb))
  assert_true(damage_covers(dmg3, frame3_aabb))

  // Cross-frame detach emits tombstone and shrinks root subtree_world_aabb to empty.
  assert_true(scene.remove_child(root, n))
  let dmg4 = scene.flush_frame()
  assert_true(damage_covers(dmg4, frame3_aabb))
  assert_eq(scene.rendered_world_aabb(n), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(root), Some(@math.Rect::empty()))
  assert_eq(scene.spatial_index_count(), 0)

  // Re-attach in Frame 5, commit, then move mid-frame AND remove_node before flush:
  // tombstone MUST cover Frame 5's committed position (NOT the uncommitted move)!
  assert_true(scene.append_child(root, n))
  ignore(scene.flush_frame())
  assert_eq(scene.rendered_world_aabb(n), Some(frame3_aabb))
  assert_true(scene.set_rect(n, @math.Rect::new(10.0, 10.0, 40.0, 40.0)))
  assert_true(scene.remove_node(n))
  let dmg6 = scene.flush_frame()
  assert_true(damage_covers(dmg6, frame3_aabb))
  assert_eq(scene.spatial_index_count(), 0)
  assert_eq(scene.subtree_world_aabb(root), Some(@math.Rect::empty()))
  assert_eq(scene.flush_frame(), [])

  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "in-place visual, Container opacity/blend_mode, z_index, same-AABB clip switch, and PointerEvents" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let group = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0)),
    ),
    rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0),
  )
  let leaf = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  assert_true(scene.append_child(root, group))
  assert_true(scene.append_child(group, leaf))
  ignore(scene.flush_frame())

  let leaf_world = @math.Rect::new(10.0, 10.0, 100.0, 100.0)
  assert_eq(scene.rendered_world_aabb(group), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(group), Some(leaf_world))

  // 1. In-place fill color change (same AABB) emits damage with 0 matrix recomputations.
  assert_true(scene.set_visual(leaf, blue_box()))
  let dmg_color = scene.flush_frame()
  assert_true(damage_covers(dmg_color, leaf_world))
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // 2. Container group opacity change emits subtree damage with 0 matrix recomputations.
  assert_true(
    scene.set_visual(group, scene.visual(group).unwrap().with_opacity(0.5)),
  )
  let dmg_opacity = scene.flush_frame()
  assert_true(damage_covers(dmg_opacity, leaf_world))
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // 3. Container group blend_mode change emits subtree damage with 0 matrix recomputations.
  assert_true(
    scene.set_visual(
      group,
      scene
      .visual(group)
      .unwrap()
      .with_blend_mode(@primitive.BlendMode::Multiply),
    ),
  )
  let dmg_blend = scene.flush_frame()
  assert_true(damage_covers(dmg_blend, leaf_world))
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // 4. Same-outer-AABB ClipShape switch (Rect -> RoundedRect) emits subtree damage.
  let rr_clip = @primitive.ClipShape::rounded_rect(
    @math.RoundedRect::uniform(@math.Rect::new(0.0, 0.0, 100.0, 100.0), 16.0),
  )
  assert_true(
    scene.set_visual(group, scene.visual(group).unwrap().with_clip(rr_clip)),
  )
  let dmg_clip = scene.flush_frame()
  assert_true(damage_covers(dmg_clip, leaf_world))

  // 5. z_index change emits subtree damage with 0 matrix recomputations.
  assert_true(scene.set_z_index(leaf, 3))
  let dmg_z = scene.flush_frame()
  assert_true(damage_covers(dmg_z, leaf_world))
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // 6. PointerEvents-only change emits zero render damage.
  assert_true(
    scene.set_visual(
      leaf,
      scene
      .visual(leaf)
      .unwrap()
      .with_pointer_events(@primitive.PointerEvents::None),
    ),
  )
  assert_eq(scene.flush_frame(), [])
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "subtree_world_aabb exact shrink across reparent, same-coords reparent, and nested empty clip" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let p1 = scene.create_node(rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0))
  let p2 = scene.create_node(rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0))
  let child = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, p1))
  assert_true(scene.append_child(root, p2))
  assert_true(scene.append_child(p1, child))
  ignore(scene.flush_frame())

  let expected = @math.Rect::new(10.0, 10.0, 50.0, 50.0)
  assert_eq(scene.subtree_world_aabb(p1), Some(expected))
  assert_eq(scene.subtree_world_aabb(p2), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(root), Some(expected))

  // Reparent child from p1 to p2 where world coordinates stay identical!
  // p1 MUST shrink to empty and p2 MUST expand to expected.
  assert_true(scene.reparent(child, p2))
  ignore(scene.flush_frame())
  assert_eq(scene.subtree_world_aabb(p1), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(p2), Some(expected))
  assert_eq(scene.subtree_world_aabb(root), Some(expected))

  // Empty ClipShape::Rect(Rect::empty()) on p2 clips all descendants to empty.
  assert_true(
    scene.set_visual(
      p2,
      @primitive.NodeVisual::container(
        clip=@primitive.ClipShape::rect(@math.Rect::empty()),
      ),
    ),
  )
  let dmg_empty_clip = scene.flush_frame()
  assert_eq(scene.self_clip_world_aabb(p2), Some(@math.Rect::empty()))
  assert_eq(scene.children_clip_world_aabb(p2), Some(@math.Rect::empty()))
  assert_eq(scene.ancestor_clip_world_aabb(child), Some(@math.Rect::empty()))
  assert_eq(scene.rendered_world_aabb(child), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(p2), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(root), Some(@math.Rect::empty()))
  assert_eq(scene.spatial_index_count(), 0)
  assert_true(damage_covers(dmg_empty_clip, expected))

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "1,000-node O(|delta_scene|) single-leaf update, spatial queries, and 4K dual-corner damage" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let leaves : Array[@math.SceneNodeId] = Array(capacity=1000)
  for g = 0; g < 10; g = g + 1 {
    let group = scene.create_node(
      rect=@math.Rect::new(0.0, g.to_double() * 200.0, 3840.0, 200.0),
    )
    assert_true(scene.append_child(root, group))
    for j = 0; j < 100; j = j + 1 {
      let leaf = scene.create_node(
        visual=blue_box(),
        rect=@math.Rect::new(j.to_double() * 30.0, 10.0, 20.0, 20.0),
      )
      assert_true(scene.append_child(group, leaf))
      leaves.push(leaf)
    }
  }

  let initial_dmg = scene.flush_frame()
  assert_true(initial_dmg.length() > 0)
  assert_eq(scene.diagnostics().active_nodes, 1010)
  assert_eq(scene.spatial_index_count(), 1000)
  assert_true(scene.validate_spatial_invariants())

  // Modify a single leaf in the 1,000-leaf tree: recomputed nodes MUST be strictly 1!
  let target = leaves[543]
  let old_aabb = scene.rendered_world_aabb(target).unwrap()
  assert_true(scene.set_rect(target, @math.Rect::new(3500.0, 100.0, 20.0, 20.0)))
  let single_dmg = scene.flush_frame()
  assert_eq(scene.last_flush_recomputed_nodes(), 1)
  assert_true(scene.validate_spatial_invariants())
  let new_aabb = scene.rendered_world_aabb(target).unwrap()
  assert_true(damage_covers(single_dmg, old_aabb))
  assert_true(damage_covers(single_dmg, new_aabb))

  // Spatial queries find target at new location and not at old location.
  let at_new = scene.query_point(new_aabb.center())
  assert_true(at_new.contains(target))
  let at_old = scene.query_point(old_aabb.center())
  assert_false(at_old.contains(target))

  let visited : Array[@math.SceneNodeId] = []
  scene.query_rect_each(new_aabb, id => visited.push(id))
  assert_true(visited.contains(target))

  // Static frame returns empty damage and 0 recomputations.
  assert_eq(scene.flush_frame(), [])
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // 4K dual-corner micro-updates must NOT degenerate into full-screen redraw.
  let corner_tl = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(0.0, 0.0, 10.0, 10.0),
  )
  let corner_br = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(3830.0, 2150.0, 10.0, 10.0),
  )
  assert_true(scene.append_child(root, corner_tl))
  assert_true(scene.append_child(root, corner_br))
  let vp_4k = @math.Rect::new(0.0, 0.0, 3840.0, 2160.0)
  let corner_dmg = scene.flush_frame(viewport=vp_4k)
  assert_eq(scene.last_flush_recomputed_nodes(), 2)
  assert_eq(corner_dmg.length(), 2)
  assert_true(damage_covers(corner_dmg, @math.Rect::new(0.0, 0.0, 10.0, 10.0)))
  assert_true(
    damage_covers(corner_dmg, @math.Rect::new(3830.0, 2150.0, 10.0, 10.0)),
  )
  let total_dmg_area = corner_dmg[0].area() + corner_dmg[1].area()
  assert_true(approx_eq(total_dmg_area, 200.0))

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "adversarial: 3-level nested clips, PathVisual negative coords, full-viewport dirty, and slot-reuse ABA in dirty queues" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 3-level nested clips: outer (0,0,100,100) -> mid at (20,20) clip (0,0,100,100) -> PathVisual with negative local coords.
  let outer = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  let mid = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0)),
    ),
    rect=@math.Rect::new(20.0, 20.0, 100.0, 100.0),
  )
  // Path from (-10, -10) to (120, 120) in mid's local coords => world (10, 10) to (140, 140),
  // clipped by mid's children_clip = (0,0,100,100) ∩ (20,20,120,120) = (20,20,80,80).
  let path = @primitive.VectorPath::from_rect(
    @math.Rect::from_ltrb(-10.0, -10.0, 120.0, 120.0),
  )
  let path_node = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::filled(
        path,
        @primitive.Paint::solid(@math.Color::from_rgb8(0, 180, 90)),
      ),
    ),
  )
  assert_true(scene.append_child(root, outer))
  assert_true(scene.append_child(outer, mid))
  assert_true(scene.append_child(mid, path_node))
  ignore(scene.flush_frame())

  assert_eq(
    scene.ancestor_clip_world_aabb(mid),
    Some(@math.Rect::new(0.0, 0.0, 100.0, 100.0)),
  )
  assert_eq(
    scene.self_clip_world_aabb(mid),
    Some(@math.Rect::new(20.0, 20.0, 100.0, 100.0)),
  )
  assert_eq(
    scene.children_clip_world_aabb(mid),
    Some(@math.Rect::new(20.0, 20.0, 80.0, 80.0)),
  )
  assert_eq(
    scene.ancestor_clip_world_aabb(path_node),
    Some(@math.Rect::new(20.0, 20.0, 80.0, 80.0)),
  )
  assert_eq(
    scene.rendered_world_aabb(path_node),
    Some(@math.Rect::new(20.0, 20.0, 80.0, 80.0)),
  )

  // Shrink outer clip to (0, 0, 50, 50) -> cascades through mid to path_node -> (20, 20, 30, 30).
  assert_true(
    scene.set_visual(
      outer,
      @primitive.NodeVisual::container(
        clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 50.0, 50.0)),
      ),
    ),
  )
  // Live clip query before flush reflects new cascade without overwriting latched rendered_world_aabb.
  assert_eq(
    scene.children_clip_world_aabb(mid),
    Some(@math.Rect::new(20.0, 20.0, 30.0, 30.0)),
  )
  assert_eq(
    scene.rendered_world_aabb(path_node),
    Some(@math.Rect::new(20.0, 20.0, 80.0, 80.0)),
  )
  let dmg_shrink = scene.flush_frame()
  assert_eq(
    scene.rendered_world_aabb(path_node),
    Some(@math.Rect::new(20.0, 20.0, 30.0, 30.0)),
  )
  assert_eq(
    scene.subtree_world_aabb(outer),
    Some(@math.Rect::new(20.0, 20.0, 30.0, 30.0)),
  )
  assert_true(
    damage_covers(dmg_shrink, @math.Rect::new(20.0, 20.0, 80.0, 80.0)),
  )

  // Slot reuse ABA while old handle sits in dirty queues:
  // mutate path_node (queues dirty), remove it, immediately allocate a new node reusing its slot.
  assert_true(scene.set_rect(path_node, @math.Rect::new(5.0, 5.0, 10.0, 10.0)))
  assert_true(scene.remove_node(path_node))
  let reused = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(300.0, 300.0, 15.0, 15.0),
  )
  assert_eq(reused.index(), path_node.index())
  assert_true(reused.gen() != path_node.gen())
  // Flush while reused is still detached: stale dirty entry for path_node MUST NOT touch reused!
  let dmg_aba = scene.flush_frame()
  assert_true(damage_covers(dmg_aba, @math.Rect::new(20.0, 20.0, 30.0, 30.0)))
  assert_eq(scene.rendered_world_aabb(reused), Some(@math.Rect::empty()))
  assert_eq(scene.spatial_index_count(), 0)
  assert_eq(scene.subtree_world_aabb(root), Some(@math.Rect::empty()))

  // Full viewport dirty marker.
  scene.mark_full_viewport_dirty()
  assert_true(scene.is_dirty())
  let vp = @math.Rect::new(0.0, 0.0, 800.0, 600.0)
  assert_eq(scene.flush_frame(viewport=vp), [vp])
  assert_false(scene.is_dirty())
  assert_eq(scene.flush_frame(viewport=vp), [])

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "DEF-01 regression: cross-parent move into detached parent via reparent/append/insert clears ghost pixels, spatial index, and stale cache, and recovers on re-attach" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Rooted subtree: root -> p1 (clip 0..200) -> mid (box 10,10,40,40) -> leaf (box 50,0,30,30).
  let p1 = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 200.0, 200.0)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 200.0, 200.0),
  )
  let mid = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(10.0, 10.0, 40.0, 40.0),
  )
  let leaf = scene.create_node(
    visual=blue_box(),
    rect=@math.Rect::new(50.0, 0.0, 30.0, 30.0),
  )
  let detached_p2 = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 300.0, 300.0)),
    ),
    rect=@math.Rect::new(400.0, 100.0, 300.0, 300.0),
  )

  assert_true(scene.append_child(root, p1))
  assert_true(scene.append_child(p1, mid))
  assert_true(scene.append_child(mid, leaf))
  ignore(scene.flush_frame())

  let mid_old = @math.Rect::new(10.0, 10.0, 40.0, 40.0)
  let leaf_old = @math.Rect::new(60.0, 10.0, 30.0, 30.0)
  assert_eq(scene.rendered_world_aabb(mid), Some(mid_old))
  assert_eq(scene.rendered_world_aabb(leaf), Some(leaf_old))
  assert_eq(scene.spatial_index_count(), 2)

  // 1. Reparent multi-level committed subtree directly into detached_p2.
  assert_true(scene.reparent(mid, detached_p2))
  // Mid-frame live queries already reflect detached_p2 while latched bounds stay intact.
  assert_false(scene.is_effectively_visible(mid))
  assert_false(scene.is_effectively_visible(leaf))
  assert_eq(scene.rendered_world_aabb(mid), Some(mid_old))

  let dmg1 = scene.flush_frame()
  assert_true(damage_covers(dmg1, mid_old))
  assert_true(damage_covers(dmg1, leaf_old))
  assert_eq(scene.spatial_index_count(), 0)
  assert_eq(scene.query_point(mid_old.center()), [])
  assert_eq(scene.query_point(leaf_old.center()), [])
  assert_eq(scene.rendered_world_aabb(mid), Some(@math.Rect::empty()))
  assert_eq(scene.rendered_world_aabb(leaf), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(mid), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(leaf), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(p1), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(root), Some(@math.Rect::empty()))
  assert_false(scene.is_effectively_visible(mid))
  assert_false(scene.is_effectively_visible(leaf))
  // Post-flush read-only transforms and clips reflect detached_p2, NOT stale p1 cache!
  assert_eq(
    scene.world_self_transform(mid),
    Some(@math.Transform2D::translate(410.0, 110.0)),
  )
  assert_eq(
    scene.world_self_transform(leaf),
    Some(@math.Transform2D::translate(460.0, 110.0)),
  )
  assert_eq(
    scene.ancestor_clip_world_aabb(mid),
    Some(@math.Rect::new(400.0, 100.0, 300.0, 300.0)),
  )
  // Static frame after detach stays clean.
  assert_false(scene.is_dirty())
  assert_eq(scene.flush_frame(), [])
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // 2. Cross-frame re-attach of detached_p2 to root fully recovers subtree.
  assert_true(scene.append_child(root, detached_p2))
  let dmg2 = scene.flush_frame()
  let mid_new = @math.Rect::new(410.0, 110.0, 40.0, 40.0)
  let leaf_new = @math.Rect::new(460.0, 110.0, 30.0, 30.0)
  assert_true(damage_covers(dmg2, mid_new))
  assert_true(damage_covers(dmg2, leaf_new))
  assert_eq(scene.rendered_world_aabb(mid), Some(mid_new))
  assert_eq(scene.rendered_world_aabb(leaf), Some(leaf_new))
  assert_eq(scene.spatial_index_count(), 2)
  assert_true(scene.is_effectively_visible(mid))
  assert_true(scene.is_effectively_visible(leaf))
  assert_eq(
    scene.subtree_world_aabb(root),
    Some(@math.Rect::new(410.0, 110.0, 80.0, 40.0)),
  )

  // 3. Same-frame move into detached_p3 via append_child + attach detached_p3 to root
  // transitions directly old -> new with zero ghost pixels and shrinks detached_p2.
  let detached_p3 = scene.create_node(
    rect=@math.Rect::new(800.0, 200.0, 200.0, 200.0),
  )
  assert_true(scene.append_child(detached_p3, mid))
  assert_true(scene.append_child(root, detached_p3))
  let dmg3 = scene.flush_frame()
  let mid_p3 = @math.Rect::new(810.0, 210.0, 40.0, 40.0)
  let leaf_p3 = @math.Rect::new(860.0, 210.0, 30.0, 30.0)
  assert_true(damage_covers(dmg3, mid_new))
  assert_true(damage_covers(dmg3, leaf_new))
  assert_true(damage_covers(dmg3, mid_p3))
  assert_true(damage_covers(dmg3, leaf_p3))
  assert_eq(scene.subtree_world_aabb(detached_p2), Some(@math.Rect::empty()))
  assert_eq(
    scene.subtree_world_aabb(detached_p3),
    Some(@math.Rect::new(810.0, 210.0, 80.0, 40.0)),
  )
  assert_eq(scene.spatial_index_count(), 2)

  // 4. Single-node insert_child into a detached parent also cleans up completely.
  let detached_p4 = scene.create_node(rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0))
  assert_true(scene.insert_child(detached_p4, 0, leaf))
  let dmg4 = scene.flush_frame()
  assert_true(damage_covers(dmg4, leaf_p3))
  assert_eq(scene.spatial_index_count(), 1)
  assert_eq(scene.rendered_world_aabb(leaf), Some(@math.Rect::empty()))
  assert_false(scene.is_effectively_visible(leaf))
  assert_eq(scene.subtree_world_aabb(mid), Some(mid_p3))

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "DEF-02 regression: set_rect size change under ancestor clip emits in-place damage without spurious empty-node damage" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let clipper = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 50.0, 50.0)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  let bordered_box = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(
      @math.Color::from_rgb8(240, 240, 240),
      stroke=Some(
        @primitive.StrokeStyle::solid(
          4.0,
          @math.Color::from_rgb8(0, 0, 0),
          alignment=@primitive.StrokeAlignment::Inside,
        ),
      ),
    ),
  )
  let child = scene.create_node(
    visual=bordered_box,
    rect=@math.Rect::new(0.0, 0.0, 100.0, 50.0),
  )
  // Empty container & hidden box to confirm resizing them produces ZERO spurious damage.
  let empty_container = scene.create_node(
    rect=@math.Rect::new(0.0, 0.0, 100.0, 50.0),
  )
  let hidden_box = scene.create_node(
    visual=bordered_box,
    rect=@math.Rect::new(0.0, 0.0, 100.0, 50.0),
    visible=false,
  )

  assert_true(scene.append_child(root, clipper))
  assert_true(scene.append_child(clipper, child))
  assert_true(scene.append_child(clipper, empty_container))
  assert_true(scene.append_child(clipper, hidden_box))
  ignore(scene.flush_frame())

  assert_eq(
    scene.rendered_world_aabb(child),
    Some(@math.Rect::new(0.0, 0.0, 50.0, 50.0)),
  )

  // Shrink width 100 -> 50 keeping (x, y) = (0, 0): clipped rendered_world_aabb stays (0,0,50,50)
  // but right inside border moves into view -> MUST emit (0, 0, 50, 50)!
  assert_true(scene.set_rect(child, @math.Rect::new(0.0, 0.0, 50.0, 50.0)))
  let dmg_resize = scene.flush_frame()
  assert_eq(dmg_resize, [@math.Rect::new(0.0, 0.0, 50.0, 50.0)])

  // Same rect short-circuits with zero dirty state and empty damage.
  assert_true(scene.set_rect(child, @math.Rect::new(0.0, 0.0, 50.0, 50.0)))
  assert_false(scene.is_dirty())
  assert_eq(scene.flush_frame(), [])

  // Resizing empty Container or hidden node emits ZERO spurious damage.
  assert_true(
    scene.set_rect(empty_container, @math.Rect::new(0.0, 0.0, 60.0, 40.0)),
  )
  assert_true(scene.set_rect(hidden_box, @math.Rect::new(0.0, 0.0, 60.0, 40.0)))
  assert_eq(scene.flush_frame(), [])

  // Static frame returns empty damage.
  assert_eq(scene.flush_frame(), [])
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
