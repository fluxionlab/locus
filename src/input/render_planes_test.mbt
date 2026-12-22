///|
fn make_plane_box(
  color : @math.Color,
  radii~ : @math.CornerRadii = @math.CornerRadii::zero(),
  opacity~ : Double = 1.0,
  clip~ : @primitive.ClipShape = @primitive.ClipShape::none(),
  pointer_events~ : @primitive.PointerEvents = @primitive.PointerEvents::Auto,
) -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(color, radii~),
    opacity~,
    clip~,
    pointer_events~,
  )
}

///|
fn make_ring_path(
  outer_size : Double,
  inner_inset : Double,
) -> @primitive.VectorPath {
  let b = @primitive.VectorPathBuilder::new(
    fill_rule=@primitive.FillRule::EvenOdd,
  )
  b.add_rect(@math.Rect::new(0.0, 0.0, outer_size, outer_size))
  b.add_rect(
    @math.Rect::new(
      inner_inset,
      inner_inset,
      outer_size - 2.0 * inner_inset,
      outer_size - 2.0 * inner_inset,
    ),
  )
  b.build()
}

///|
test "HitTestOptions: plane constructor, accessors, and with_plane preserve options" {
  let nan = 0.0 / 0.0
  let def = @input.HitTestOptions::default()
  assert_eq(def.plane(), None)
  assert_eq(def.tolerance(), None)
  assert_false(def.use_spatial_index())

  let pruned = @input.HitTestOptions::spatial_pruned()
  assert_eq(pruned.plane(), None)
  assert_true(pruned.use_spatial_index())

  let opts = @input.HitTestOptions::new(
    tolerance=Some(0.25),
    use_spatial_index=true,
    plane=Some(1),
  )
  assert_eq(opts.tolerance(), Some(0.25))
  assert_true(opts.use_spatial_index())
  assert_eq(opts.plane(), Some(1))

  let neg_plane = opts.with_plane(Some(-7))
  assert_eq(neg_plane.tolerance(), Some(0.25))
  assert_true(neg_plane.use_spatial_index())
  assert_eq(neg_plane.plane(), Some(-7))

  let sanitized = neg_plane
    .with_tolerance(Some(nan))
    .with_spatial_index(false)
  assert_eq(sanitized.tolerance(), None)
  assert_false(sanitized.use_spatial_index())
  assert_eq(sanitized.plane(), Some(-7))
  assert_eq(sanitized.with_plane(None), def)
}

///|
test "hit_test_subtree*: liveness, detachment, non-finite coords, and O(depth) strict ancestor gating" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Build transformed + scrolled + clipped ancestor chain:
  // root -> outer (rotate +90 around center, scroll (10, 20), RoundedRect clip)
  //      -> mid (PointerEvents::BoxNone, scale 2x, Path clip)
  //      -> sub_root (Container) -> leaf (Box)
  let outer_clip = @primitive.ClipShape::rounded_rect(
    @math.RoundedRect::uniform(@math.Rect::new(0.0, 0.0, 200.0, 200.0), 20.0),
  )
  let outer = scene.create_node(
    visual=@primitive.NodeVisual::container(clip=outer_clip),
    rect=@math.Rect::new(100.0, 100.0, 200.0, 200.0),
    transform_origin=@math.Vec2::new(100.0, 100.0),
    local_transform=@math.Transform2D::rotate(@core_math.PI / 2.0),
    scroll_offset=@math.Vec2::new(10.0, 20.0),
  )
  let mid_clip_path = make_rect_path(0.0, 0.0, 90.0, 90.0)
  let mid = scene.create_node(
    visual=make_plane_box(
      @math.Color::from_rgb8(200, 200, 200),
      clip=@primitive.ClipShape::path(mid_clip_path),
      pointer_events=@primitive.PointerEvents::BoxNone,
    ),
    rect=@math.Rect::new(20.0, 30.0, 90.0, 90.0),
    local_transform=@math.Transform2D::scale(2.0, 2.0),
  )
  let sub_root = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(40, 120, 220)),
    rect=@math.Rect::new(10.0, 10.0, 40.0, 40.0),
  )
  let leaf = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(240, 80, 60)),
    rect=@math.Rect::new(5.0, 5.0, 20.0, 20.0),
  )
  // Higher z-index sibling outside sub_root overlapping the exact same world coords.
  let outside_sibling = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(10, 10, 10)),
    rect=@math.Rect::new(0.0, 0.0, 400.0, 400.0),
    z_index=100,
  )
  // Detached node (valid handle, not attached to scene.root()).
  let detached = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(0, 200, 0)),
    rect=@math.Rect::new(0.0, 0.0, 400.0, 400.0),
  )
  let removed = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(0, 0, 200)),
    rect=@math.Rect::new(0.0, 0.0, 400.0, 400.0),
  )
  assert_true(scene.remove_node(removed))

  assert_true(scene.append_child(root, outer))
  assert_true(scene.append_child(outer, mid))
  assert_true(scene.append_child(mid, sub_root))
  assert_true(scene.append_child(sub_root, leaf))
  assert_true(scene.append_child(root, outside_sibling))
  ignore(scene.flush_frame())

  let leaf_local = @math.Vec2::new(8.0, 10.0)
  let leaf_world = scene.local_to_world_point(leaf, leaf_local).unwrap()
  let sub_only_world = scene
    .local_to_world_point(sub_root, @math.Vec2::new(35.0, 35.0))
    .unwrap()

  // Invalid, removed, and detached subtree roots return None / (None, 0) / [].
  for bad_root in [@math.SceneNodeId::none(), removed, detached] {
    assert_eq(@input.hit_test_subtree(scene, bad_root, leaf_world), None)
    assert_eq(
      @input.hit_test_subtree_xy(
        scene,
        bad_root,
        leaf_world.x(),
        leaf_world.y(),
      ),
      None,
    )
    assert_eq(
      @input.hit_test_subtree_with_stats(scene, bad_root, leaf_world),
      (None, 0),
    )
    assert_eq(
      @input.hit_test_subtree_xy_with_stats(
        scene,
        bad_root,
        leaf_world.x(),
        leaf_world.y(),
      ),
      (None, 0),
    )
    assert_eq(@input.hit_test_all_subtree(scene, bad_root, leaf_world), [])
    assert_eq(
      @input.hit_test_xy_all_subtree(
        scene,
        bad_root,
        leaf_world.x(),
        leaf_world.y(),
      ),
      [],
    )
  }

  // Non-finite coordinates are rejected immediately.
  let nan = 0.0 / 0.0
  let inf = 1.0 / 0.0
  for bad in [(nan, 0.0), (0.0, nan), (inf, 10.0), (10.0, -inf)] {
    let (bx, by) = bad
    assert_eq(@input.hit_test_subtree_xy(scene, sub_root, bx, by), None)
    assert_eq(
      @input.hit_test_subtree_xy_with_stats(scene, sub_root, bx, by),
      (None, 0),
    )
    assert_eq(@input.hit_test_xy_all_subtree(scene, sub_root, bx, by), [])
    assert_eq(@input.hit_test_plane_xy(scene, 0, bx, by), None)
    assert_eq(
      @input.hit_test_plane_xy_with_stats(scene, 0, bx, by),
      (None, 0),
    )
    assert_eq(@input.hit_test_plane_xy_all(scene, 0, bx, by), [])
  }

  // Full-tree hit_test hits outside_sibling (z=100), while hit_test_subtree
  // ignores outside_sibling and hits leaf with complete root->target path.
  assert_eq(
    @input.hit_test(scene, leaf_world).map(r => r.target()),
    Some(outside_sibling),
  )
  let sub_hit = @input.hit_test_subtree(scene, sub_root, leaf_world).unwrap()
  assert_eq(sub_hit.target(), leaf)
  assert_eq(sub_hit.node_path(), [root, outer, mid, sub_root, leaf])
  assert_eq(sub_hit.depth(), 5)
  assert_true(vec2_approx_eq(sub_hit.local_pos(), leaf_local))

  // Hide outside_sibling and assert 100% exact HitTestResult equality with full-tree hit_test
  // on both exact and spatial_pruned paths.
  assert_true(scene.set_visible(outside_sibling, false))
  ignore(scene.flush_frame())
  let full_hit = @input.hit_test(scene, leaf_world).unwrap()
  assert_eq(sub_hit, full_hit)
  assert_eq(
    @input.hit_test_subtree(
      scene,
      sub_root,
      leaf_world,
      options=@input.HitTestOptions::spatial_pruned(),
    ),
    Some(full_hit),
  )
  assert_eq(
    @input.hit_test_subtree_xy(scene, sub_root, leaf_world.x(), leaf_world.y()),
    Some(full_hit),
  )
  let all_sub = @input.hit_test_all_subtree(scene, sub_root, leaf_world)
  assert_eq(all_sub.map(r => r.target()), [leaf, sub_root])
  assert_eq(
    @input.hit_test_xy_all_subtree(
      scene,
      sub_root,
      leaf_world.x(),
      leaf_world.y(),
    ),
    all_sub,
  )
  // Self-hit on sub_root when leaf is missed.
  assert_eq(
    @input.hit_test_subtree(scene, sub_root, sub_only_world).map(r => r.target()),
    Some(sub_root),
  )

  // Strict ancestor clip gate: point inside outer's rounded cut corner (1, 1)
  // fails outer's RoundedRect clip even if a child extends there.
  let corner_child = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(90, 90, 90)),
    rect=@math.Rect::new(0.0, 0.0, 40.0, 40.0),
  )
  assert_true(scene.append_child(outer, corner_child))
  assert_true(scene.set_scroll_offset(outer, @math.Vec2::zero()))
  ignore(scene.flush_frame())
  let cut_corner_world = scene
    .local_to_world_point(outer, @math.Vec2::new(1.0, 1.0))
    .unwrap()
  assert_eq(
    @input.hit_test_subtree_with_stats(scene, corner_child, cut_corner_world),
    (None, 0),
  )
  let inside_corner_world = scene
    .local_to_world_point(outer, @math.Vec2::new(25.0, 25.0))
    .unwrap()
  assert_eq(
    @input.hit_test_subtree(scene, corner_child, inside_corner_world).map(r => {
      r.target()
    }),
    Some(corner_child),
  )
  // Restore outer scroll offset for remaining ancestor gate tests.
  assert_true(scene.set_scroll_offset(outer, @math.Vec2::new(10.0, 20.0)))
  ignore(scene.flush_frame())

  // Ancestor clip gate on mid's Path clip: point outside (0..90, 0..90) fails.
  let clipped_child = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(10, 200, 10)),
    rect=@math.Rect::new(95.0, 10.0, 20.0, 20.0),
  )
  assert_true(scene.append_child(mid, clipped_child))
  ignore(scene.flush_frame())
  let outside_mid_clip = scene
    .local_to_world_point(clipped_child, @math.Vec2::new(5.0, 5.0))
    .unwrap()
  assert_eq(
    @input.hit_test_subtree_with_stats(scene, clipped_child, outside_mid_clip),
    (None, 0),
  )

  // Strict ancestor visible == false -> (None, 0).
  assert_true(scene.set_visible(outer, false))
  ignore(scene.flush_frame())
  assert_eq(
    @input.hit_test_subtree_with_stats(scene, sub_root, leaf_world),
    (None, 0),
  )
  assert_true(scene.set_visible(outer, true))

  // Strict ancestor PointerEvents::None -> (None, 0).
  let saved_mid_vis = scene.visual(mid).unwrap()
  assert_true(
    scene.set_visual(
      mid,
      saved_mid_vis.with_pointer_events(@primitive.PointerEvents::None),
    ),
  )
  ignore(scene.flush_frame())
  assert_eq(
    @input.hit_test_subtree_with_stats(scene, sub_root, leaf_world),
    (None, 0),
  )

  // Strict ancestor PointerEvents::BoxOnly (tests_children == false) -> (None, 0).
  assert_true(
    scene.set_visual(
      mid,
      saved_mid_vis.with_pointer_events(@primitive.PointerEvents::BoxOnly),
    ),
  )
  ignore(scene.flush_frame())
  assert_eq(
    @input.hit_test_subtree_with_stats(scene, sub_root, leaf_world),
    (None, 0),
  )
  assert_true(scene.set_visual(mid, saved_mid_vis))

  // Strict ancestor singular transform (scale 0, 0) -> (None, 0).
  assert_true(
    scene.set_local_transform(mid, @math.Transform2D::scale(0.0, 0.0)),
  )
  ignore(scene.flush_frame())
  assert_eq(
    @input.hit_test_subtree_with_stats(scene, sub_root, leaf_world),
    (None, 0),
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "hit_test_plane*: plane isolation, overflow planes, dirty planes, and PointerRouter routing" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let scope = rt.create_scope()
  let root = scene.root()

  // Plane 0 container with transform & scroll holding a plane 1 child and a plane 0 sibling.
  let p0_host = scene.create_node(
    visual=@primitive.NodeVisual::container(),
    rect=@math.Rect::new(20.0, 30.0, 300.0, 300.0),
    scroll_offset=@math.Vec2::new(5.0, 10.0),
    scope~,
  )
  let p0_box = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(100, 100, 100)),
    rect=@math.Rect::new(15.0, 20.0, 100.0, 100.0),
    z_index=1,
    scope~,
  )
  let p1_box = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(255, 120, 0)),
    rect=@math.Rect::new(15.0, 20.0, 100.0, 100.0),
    z_index=5,
    plane=Some(1),
    scope~,
  )
  // Overflow planes: -7 and 100 share bit 63 in subtree_plane_mask, must never cross-hit.
  let p_neg = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(0, 180, 180)),
    rect=@math.Rect::new(15.0, 20.0, 100.0, 100.0),
    z_index=10,
    plane=Some(-7),
    scope~,
  )
  let p_high = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(180, 0, 180)),
    rect=@math.Rect::new(15.0, 20.0, 100.0, 100.0),
    z_index=12,
    plane=Some(100),
    scope~,
  )
  let p1_lower = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(200, 80, 0)),
    rect=@math.Rect::new(15.0, 20.0, 100.0, 100.0),
    z_index=2,
    plane=Some(1),
    scope~,
  )
  assert_true(scene.append_child(root, p0_host))
  assert_true(scene.append_child(p0_host, p0_box))
  assert_true(scene.append_child(p0_host, p1_lower))
  assert_true(scene.append_child(p0_host, p1_box))
  assert_true(scene.append_child(p0_host, p_neg))
  assert_true(scene.append_child(p0_host, p_high))
  ignore(scene.flush_frame())

  // World point inside all 5 boxes: p0_host=(20,30) - scroll=(5,10) + box=(15,20) = (30,40)
  let pt = @math.Vec2::new(50.0, 60.0)
  assert_eq(
    @input.hit_test_plane(scene, @scene.BASE_PLANE, pt).map(r => r.target()),
    Some(p0_box),
  )
  assert_eq(
    @input.hit_test_plane_xy(scene, 1, pt.x(), pt.y()).map(r => r.target()),
    Some(p1_box),
  )
  assert_eq(
    @input.hit_test_plane(scene, -7, pt).map(r => r.target()),
    Some(p_neg),
  )
  assert_eq(
    @input.hit_test_plane(scene, 100, pt).map(r => r.target()),
    Some(p_high),
  )
  assert_eq(@input.hit_test_plane_with_stats(scene, 2, pt), (None, 0))
  assert_eq(
    @input.hit_test_plane_xy_with_stats(scene, 2, pt.x(), pt.y()),
    (None, 0),
  )
  // Another overflow plane not present (999) finds nothing.
  assert_eq(@input.hit_test_plane(scene, 999, pt), None)

  // hit_test_plane_all matches filtered full-tree hit_test_all identically.
  let p1_all = @input.hit_test_plane_all(scene, 1, pt)
  let full_all = @input.hit_test_all(scene, pt)
  let full_p1 = full_all.filter(r => {
    scene.effective_plane(r.target()) == Some(1)
  })
  assert_eq(p1_all, full_p1)
  assert_eq(p1_all.map(r => r.target()), [p1_box, p1_lower])
  assert_eq(p1_all[0].node_path(), [root, p0_host, p1_box])
  assert_eq(
    @input.hit_test_plane_xy_all(scene, 1, pt.x(), pt.y()),
    p1_all,
  )

  // hit_test_plane overrides any plane already set on options while preserving other fields.
  assert_eq(
    @input.hit_test_plane(
      scene,
      1,
      pt,
      options=@input.HitTestOptions::new(
        tolerance=Some(0.25),
        use_spatial_index=true,
        plane=Some(99),
      ),
    ).map(r => r.target()),
    Some(p1_box),
  )

  // Unflushed dirty plane mutations:
  // 1) Change root() plane to 4 (p0_host and p0_box inherit 4 without flush).
  assert_true(scene.set_plane(root, Some(4)))
  assert_eq(
    @input.hit_test_plane(scene, 4, pt).map(r => r.target()),
    Some(p0_box),
  )
  assert_eq(@input.hit_test_plane(scene, 0, pt), None)
  assert_true(scene.set_plane(root, None))
  // 2) Change ancestor p0_host to plane 5 (p0_box inherits 5 without flush).
  assert_true(scene.set_plane(p0_host, Some(5)))
  assert_eq(
    @input.hit_test_plane(scene, 5, pt).map(r => r.target()),
    Some(p0_box),
  )
  assert_eq(
    @input.hit_test_subtree(
      scene,
      p0_box,
      pt,
      options=@input.HitTestOptions::default().with_plane(Some(5)),
    ).map(r => r.target()),
    Some(p0_box),
  )
  // Stale plane 0 must NOT hit p0_box anymore!
  assert_eq(@input.hit_test_plane(scene, 0, pt), None)
  // 3) Clear override on p1_box so it inherits 5 from p0_host (still unflushed).
  assert_true(scene.set_plane(p1_box, None))
  assert_eq(
    @input.hit_test_plane_all(scene, 5, pt).map(r => r.target()),
    [p1_box, p0_box],
  )
  assert_eq(
    @input.hit_test_plane_all(scene, 1, pt).map(r => r.target()),
    [p1_lower],
  )
  // 4) Unflushed reparent of p0_box under a clean plane-8 parent: inherits 8 immediately.
  let p8_parent = scene.create_node(
    visual=@primitive.NodeVisual::container(),
    rect=@math.Rect::new(20.0, 30.0, 300.0, 300.0),
    scroll_offset=@math.Vec2::new(5.0, 10.0),
    plane=Some(8),
    scope~,
  )
  assert_true(scene.append_child(root, p8_parent))
  ignore(scene.flush_frame())
  assert_true(scene.reparent(p0_box, p8_parent))
  assert_eq(
    @input.hit_test_plane(scene, 8, pt).map(r => r.target()),
    Some(p0_box),
  )
  assert_eq(
    @input.hit_test_subtree(
      scene,
      p0_box,
      pt,
      options=@input.HitTestOptions::default().with_plane(Some(8)),
    ).map(r => r.target()),
    Some(p0_box),
  )
  assert_eq(@input.hit_test_plane(scene, 5, pt).map(r => r.target()), Some(p1_box))
  assert_true(scene.reparent(p0_box, p0_host))
  assert_true(scene.remove_node(p8_parent))
  // Restore clean state for PointerRouter check.
  assert_true(scene.set_plane(p0_host, None))
  assert_true(scene.set_plane(p1_box, Some(1)))
  ignore(scene.flush_frame())

  // PointerRouter::dispatch with HitTestOptions::with_plane(Some(1)) routes only to plane 1.
  let log : Array[String] = []
  ignore(
    router.on(
      p0_box,
      @input.PointerEventKind::Down,
      _ => log.push("p0:down"),
      scope~,
    ),
  )
  ignore(
    router.on(
      p1_box,
      @input.PointerEventKind::Enter,
      _ => log.push("p1:enter"),
      scope~,
    ),
  )
  ignore(
    router.on(
      p1_box,
      @input.PointerEventKind::Down,
      _ => log.push("p1:down"),
      scope~,
    ),
  )
  let p1_opts = @input.HitTestOptions::default().with_plane(Some(1))
  let res = router.dispatch(
    scene,
    @input.PointerInput::down(pt, pointer_id=1),
    options=p1_opts,
  )
  assert_eq(res.target(), Some(p1_box))
  assert_eq(log, ["p1:enter", "p1:down"])

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(router.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "narrow-phase fidelity & inkless transparent DismissScrim hit/pass-through" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Base canvas button on plane 0.
  let base_btn = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(50, 90, 200)),
    rect=@math.Rect::new(0.0, 0.0, 500.0, 500.0),
  )
  assert_true(scene.append_child(root, base_btn))

  // Overlay layer on plane 1.
  let overlay = scene.create_node(
    visual=@primitive.NodeVisual::container(),
    rect=@math.Rect::new(0.0, 0.0, 500.0, 500.0),
    plane=Some(1),
  )
  assert_true(scene.append_child(root, overlay))

  // Variant A: inkless BoxVisual::new(fill=Paint::none()) DismissScrim.
  let scrim_inkless = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::new(fill=@primitive.Paint::none()),
      pointer_events=@primitive.PointerEvents::Auto,
    ),
    rect=@math.Rect::new(20.0, 20.0, 160.0, 160.0),
  )
  // Variant B: opacity == 0.0 BoxVisual DismissScrim.
  let scrim_zero_alpha = scene.create_node(
    visual=make_plane_box(
      @math.Color::from_rgb8(0, 0, 0),
      opacity=0.0,
      pointer_events=@primitive.PointerEvents::Auto,
    ),
    rect=@math.Rect::new(220.0, 20.0, 160.0, 160.0),
  )
  // Rounded box, EvenOdd ring VectorPath, TextRun, Image, and singular node on plane 1.
  let rounded_item = scene.create_node(
    visual=make_plane_box(
      @math.Color::from_rgb8(255, 255, 255),
      radii=@math.CornerRadii::uniform(16.0),
    ),
    rect=@math.Rect::new(40.0, 220.0, 100.0, 60.0),
  )
  let ring_node = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::filled(
        make_ring_path(80.0, 20.0),
        @primitive.Paint::solid(@math.Color::from_rgb8(0, 160, 80)),
      ),
    ),
    rect=@math.Rect::new(200.0, 220.0, 80.0, 80.0),
  )
  let text_node = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(@math.Color::black()),
    ),
    rect=@math.Rect::new(320.0, 220.0, 80.0, 24.0),
  )
  let img_node = scene.create_node(
    visual=@primitive.NodeVisual::from_image(
      @primitive.ImageVisual::new(@primitive.ImageId::from_raw(7)),
    ),
    rect=@math.Rect::new(320.0, 260.0, 60.0, 40.0),
  )
  let singular_node = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(255, 0, 0)),
    rect=@math.Rect::new(40.0, 320.0, 80.0, 40.0),
    local_transform=@math.Transform2D::scale(0.0, 1.0),
  )
  for n in [
    scrim_inkless,
    scrim_zero_alpha,
    rounded_item,
    ring_node,
    text_node,
    img_node,
    singular_node,
  ] {
    assert_true(scene.append_child(overlay, n))
  }
  ignore(scene.flush_frame())

  // Confirm scrim_inkless genuinely has empty rendered_world_aabb (not in SpatialIndex).
  assert_eq(scene.rendered_world_aabb(scrim_inkless), Some(@math.Rect::empty()))

  // Both DismissScrim variants hit inside and pass through (None) on blank overlay space.
  let pt_scrim_a = @math.Vec2::new(80.0, 80.0)
  let pt_scrim_b = @math.Vec2::new(280.0, 80.0)
  let pt_blank = @math.Vec2::new(480.0, 480.0)
  assert_eq(
    @input.hit_test_plane(scene, 1, pt_scrim_a).map(r => r.target()),
    Some(scrim_inkless),
  )
  assert_eq(
    @input.hit_test_subtree(scene, overlay, pt_scrim_a).map(r => r.target()),
    Some(scrim_inkless),
  )
  assert_eq(
    @input.hit_test_plane(scene, 1, pt_scrim_b).map(r => r.target()),
    Some(scrim_zero_alpha),
  )
  assert_eq(
    @input.hit_test_subtree(scene, overlay, pt_scrim_b).map(r => r.target()),
    Some(scrim_zero_alpha),
  )
  // Blank space on plane 1 returns None even though base_btn covers (480, 480) on plane 0.
  assert_eq(@input.hit_test_plane(scene, 1, pt_blank), None)
  assert_eq(@input.hit_test_subtree(scene, overlay, pt_blank), None)
  assert_eq(
    @input.hit_test_plane(scene, 0, pt_blank).map(r => r.target()),
    Some(base_btn),
  )

  // Rounded corner cut vs interior.
  assert_eq(@input.hit_test_plane(scene, 1, @math.Vec2::new(41.0, 221.0)), None)
  assert_eq(
    @input.hit_test_plane(scene, 1, @math.Vec2::new(90.0, 250.0)).map(r => {
      r.target()
    }),
    Some(rounded_item),
  )

  // EvenOdd ring VectorPath: ring body hits, center hole misses on plane 1.
  assert_eq(
    @input.hit_test_plane(scene, 1, @math.Vec2::new(210.0, 260.0)).map(r => {
      r.target()
    }),
    Some(ring_node),
  )
  assert_eq(
    @input.hit_test_plane(scene, 1, @math.Vec2::new(240.0, 260.0)),
    None,
  )

  // TextRun, Image, and singular node defense.
  assert_eq(
    @input.hit_test_plane(scene, 1, @math.Vec2::new(340.0, 232.0)).map(r => {
      r.target()
    }),
    Some(text_node),
  )
  assert_eq(
    @input.hit_test_plane(scene, 1, @math.Vec2::new(340.0, 280.0)).map(r => {
      r.target()
    }),
    Some(img_node),
  )
  assert_eq(
    @input.hit_test_plane(scene, 1, @math.Vec2::new(60.0, 340.0)),
    None,
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "use_spatial_index scoped pruning (L-04): self-hit, ancestor-edge isolation, plane & subtree isolation" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Two sibling subtrees overlapping at (50, 50):
  // sub_a (BoxVisual itself on plane 0, plus children on planes 0 and 1 with z-index tie)
  // sub_b (higher z-index sibling on plane 1 outside sub_a)
  let wrapper = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(20, 20, 20)),
    rect=@math.Rect::new(0.0, 0.0, 200.0, 200.0),
  )
  let sub_a = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(60, 60, 180)),
    rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0),
  )
  let sub_a_p1_first = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(200, 60, 60)),
    rect=@math.Rect::new(10.0, 10.0, 80.0, 80.0),
    z_index=5,
    plane=Some(1),
  )
  let sub_a_p1_second = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(240, 100, 60)),
    rect=@math.Rect::new(10.0, 10.0, 80.0, 80.0),
    z_index=5,
    plane=Some(1),
  )
  let sub_a_p2 = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(60, 200, 60)),
    rect=@math.Rect::new(10.0, 10.0, 80.0, 80.0),
    z_index=20,
    plane=Some(2),
  )
  let sub_b = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(255, 255, 0)),
    rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0),
    z_index=50,
    plane=Some(1),
  )
  // Leaf-only subtree root (no descendants) to test L-04 cid == subtree_root -> Some(empty_map).
  let leaf_root = scene.create_node(
    visual=make_plane_box(@math.Color::from_rgb8(10, 150, 250)),
    rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0),
    plane=Some(3),
  )

  assert_true(scene.append_child(root, wrapper))
  assert_true(scene.append_child(wrapper, sub_a))
  assert_true(scene.append_child(sub_a, sub_a_p1_first))
  assert_true(scene.append_child(sub_a, sub_a_p1_second))
  assert_true(scene.append_child(sub_a, sub_a_p2))
  assert_true(scene.append_child(wrapper, sub_b))
  assert_true(scene.append_child(wrapper, leaf_root))
  ignore(scene.flush_frame())

  let pt = @math.Vec2::new(50.0, 50.0)
  let spatial_opts = @input.HitTestOptions::spatial_pruned()

  // L-04: cid == subtree_root with no descendants hits itself cleanly.
  assert_eq(
    @input.hit_test_subtree(scene, leaf_root, pt, options=spatial_opts).map(r => {
      r.target()
    }),
    Some(leaf_root),
  )
  assert_eq(
    @input.hit_test_subtree(
      scene,
      leaf_root,
      pt,
      options=spatial_opts.with_plane(Some(3)),
    ).map(r => r.target()),
    Some(leaf_root),
  )
  // Mismatched plane on leaf_root returns (None, 0).
  assert_eq(
    @input.hit_test_subtree_with_stats(
      scene,
      leaf_root,
      pt,
      options=spatial_opts.with_plane(Some(1)),
    ),
    (None, 0),
  )

  // sub_a scoped to plane 0 hits ONLY sub_a itself (never wrapper or sub_b or sub_a's plane 1/2 children).
  assert_eq(
    @input.hit_test_subtree(
      scene,
      sub_a,
      pt,
      options=spatial_opts.with_plane(Some(0)),
    ).map(r => r.target()),
    Some(sub_a),
  )

  // sub_a scoped to plane 1 hits sub_a_p1_second then sub_a_p1_first (never sub_b outside sub_a, never sub_a_p2).
  let spatial_sub_p1 = @input.hit_test_all_subtree(
    scene,
    sub_a,
    pt,
    options=spatial_opts.with_plane(Some(1)),
  )
  let exact_sub_p1 = @input.hit_test_all_subtree(
    scene,
    sub_a,
    pt,
    options=@input.HitTestOptions::default().with_plane(Some(1)),
  )
  assert_eq(spatial_sub_p1, exact_sub_p1)
  assert_eq(
    spatial_sub_p1.map(r => r.target()),
    [sub_a_p1_second, sub_a_p1_first],
  )

  // Plane-level spatial_pruned matches exact traversal across all planes.
  for p in [0, 1, 2, 3, 4] {
    assert_eq(
      @input.hit_test_plane_all(scene, p, pt, options=spatial_opts),
      @input.hit_test_plane_all(scene, p, pt),
    )
  }

  // Dirty frame fallback when use_spatial_index = true keeps exact scoped semantics.
  assert_true(scene.set_plane(sub_a_p2, Some(1)))
  assert_true(scene.is_dirty())
  assert_eq(
    @input.hit_test_subtree(
      scene,
      sub_a,
      pt,
      options=spatial_opts.with_plane(Some(1)),
    ).map(r => r.target()),
    Some(sub_a_p2),
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "10,000 base nodes + 5 overlay nodes: O(1)/O(K) visited count pruning" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let base_layer = scene.create_node(
    visual=@primitive.NodeVisual::container(),
    rect=@math.Rect::new(0.0, 0.0, 2000.0, 2000.0),
  )
  let overlay_layer = scene.create_node(
    visual=@primitive.NodeVisual::container(),
    rect=@math.Rect::new(0.0, 0.0, 2000.0, 2000.0),
  )
  assert_true(scene.append_child(root, base_layer))
  assert_true(scene.append_child(root, overlay_layer))

  let base_vis = make_plane_box(@math.Color::from_rgb8(180, 190, 200))
  let mut first_base = @math.SceneNodeId::none()
  for i = 0; i < 10000; i = i + 1 {
    let col = (i % 100).to_double()
    let row = (i / 100).to_double()
    let n = scene.create_node(
      visual=base_vis,
      rect=@math.Rect::new(col * 16.0, row * 16.0, 12.0, 12.0),
    )
    if i == 0 {
      first_base = n
    }
    assert_true(scene.append_child(base_layer, n))
  }
  ignore(scene.flush_frame())

  // 1) Empty overlay: plane 1 has 0 nodes -> O(1) short-circuit (visited == 0).
  let probe = @math.Vec2::new(60.0, 60.0)
  let (empty_plane_hit, empty_plane_visited) = @input.hit_test_plane_with_stats(
    scene, 1, probe,
  )
  assert_eq(empty_plane_hit, None)
  assert_eq(empty_plane_visited, 0)

  // Empty overlay_layer subtree -> visited <= 1.
  let (empty_sub_hit, empty_sub_visited) = @input.hit_test_subtree_with_stats(
    scene, overlay_layer, probe,
  )
  assert_eq(empty_sub_hit, None)
  assert_true(empty_sub_visited <= 1)

  // 2) Add 5 overlay nodes on plane 1 (1 inkless DismissScrim + 4 menu items).
  assert_true(scene.set_plane(overlay_layer, Some(1)))
  let scrim = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::new(fill=@primitive.Paint::none()),
      pointer_events=@primitive.PointerEvents::Auto,
    ),
    rect=@math.Rect::new(0.0, 0.0, 400.0, 400.0),
  )
  assert_true(scene.append_child(overlay_layer, scrim))
  let mut target_item = @math.SceneNodeId::none()
  for k = 0; k < 4; k = k + 1 {
    let item = scene.create_node(
      visual=make_plane_box(@math.Color::from_rgb8(255, 255, 255)),
      rect=@math.Rect::new(40.0, 40.0 + k.to_double() * 36.0, 160.0, 32.0),
    )
    if k == 2 {
      target_item = item
    }
    assert_true(scene.append_child(overlay_layer, item))
  }
  ignore(scene.flush_frame())

  // Querying plane 1 hits item, inkless scrim, or blank space all with visited <= 16.
  let item_pt = @math.Vec2::new(80.0, 120.0)
  let scrim_pt = @math.Vec2::new(300.0, 300.0)
  let blank_pt = @math.Vec2::new(900.0, 900.0)

  let (h_item, v_item) = @input.hit_test_plane_with_stats(scene, 1, item_pt)
  assert_eq(h_item.map(r => r.target()), Some(target_item))
  assert_true(v_item <= 16)

  let (h_scrim, v_scrim) = @input.hit_test_plane_with_stats(scene, 1, scrim_pt)
  assert_eq(h_scrim.map(r => r.target()), Some(scrim))
  assert_true(v_scrim <= 16)

  let (h_blank, v_blank) = @input.hit_test_plane_with_stats(scene, 1, blank_pt)
  assert_eq(h_blank, None)
  assert_true(v_blank <= 16)

  let (h_sub, v_sub) = @input.hit_test_subtree_with_stats(
    scene, overlay_layer, scrim_pt,
  )
  assert_eq(h_sub.map(r => r.target()), Some(scrim))
  assert_true(v_sub <= 16)

  // Dirty base mutation (unflushed) must NOT degrade plane 1 O(K) pruning!
  assert_true(
    scene.set_rect(first_base, @math.Rect::new(2.0, 2.0, 12.0, 12.0)),
  )
  assert_true(scene.is_dirty())
  let (h_dirty, v_dirty) = @input.hit_test_plane_with_stats(scene, 1, item_pt)
  assert_eq(h_dirty.map(r => r.target()), Some(target_item))
  assert_true(v_dirty <= 16)

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
