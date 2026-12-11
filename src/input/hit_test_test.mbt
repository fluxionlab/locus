///|
fn approx_eq(a : Double, b : Double, eps~ : Double = 1.0e-6) -> Bool {
  (a - b).abs() <= eps
}

///|
fn vec2_approx_eq(
  a : @math.Vec2,
  b : @math.Vec2,
  eps~ : Double = 1.0e-6,
) -> Bool {
  approx_eq(a.x(), b.x(), eps~) && approx_eq(a.y(), b.y(), eps~)
}

///|
fn make_rect_path(
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  ccw~ : Bool = false,
  fill_rule~ : @primitive.FillRule = @primitive.FillRule::NonZero,
) -> @primitive.VectorPath {
  let b = @primitive.VectorPathBuilder::new(fill_rule~)
  if !ccw {
    b.move_to(@math.Vec2::new(x, y))
    b.line_to(@math.Vec2::new(x + w, y))
    b.line_to(@math.Vec2::new(x + w, y + h))
    b.line_to(@math.Vec2::new(x, y + h))
    b.close()
  } else {
    b.move_to(@math.Vec2::new(x, y))
    b.line_to(@math.Vec2::new(x, y + h))
    b.line_to(@math.Vec2::new(x + w, y + h))
    b.line_to(@math.Vec2::new(x + w, y))
    b.close()
  }
  b.build()
}

///|
test "HitTestOptions sanitizes non-finite and non-positive tolerance (zero-NaN Eq)" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0

  let def = @input.HitTestOptions::default()
  assert_eq(def.tolerance(), None)
  assert_false(def.use_spatial_index())

  let pruned = @input.HitTestOptions::spatial_pruned()
  assert_eq(pruned.tolerance(), None)
  assert_true(pruned.use_spatial_index())

  assert_eq(@input.HitTestOptions::new(tolerance=Some(nan)), def)
  assert_eq(@input.HitTestOptions::new(tolerance=Some(pos_inf)), def)
  assert_eq(@input.HitTestOptions::new(tolerance=Some(neg_inf)), def)
  assert_eq(@input.HitTestOptions::new(tolerance=Some(0.0)), def)
  assert_eq(@input.HitTestOptions::new(tolerance=Some(-0.0)), def)
  assert_eq(@input.HitTestOptions::new(tolerance=Some(-2.5)), def)

  let custom = def.with_tolerance(Some(0.125)).with_spatial_index(true)
  assert_eq(custom.tolerance(), Some(0.125))
  assert_true(custom.use_spatial_index())
  assert_eq(custom.with_tolerance(Some(nan)), pruned)
}

///|
test "hit_test_xy* rejects NaN and +/-Infinity even when origin (0, 0) has a visible box" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let origin_box = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(255, 0, 0)),
    ),
    rect=@math.Rect::new(-50.0, -50.0, 100.0, 100.0),
  )
  assert_true(scene.append_child(root, origin_box))
  ignore(scene.flush_frame())

  // Sanity: finite (0, 0) hits origin_box.
  let ok = @input.hit_test_xy(scene, 0.0, 0.0)
  assert_true(ok is Some(_))
  assert_eq(ok.unwrap().target(), origin_box)

  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let bad_coords : Array[(Double, Double)] = [
    (nan, 0.0),
    (0.0, nan),
    (nan, nan),
    (pos_inf, 0.0),
    (0.0, pos_inf),
    (neg_inf, 0.0),
    (0.0, neg_inf),
    (pos_inf, neg_inf),
  ]
  let opts_list = [
    @input.HitTestOptions::default(),
    @input.HitTestOptions::spatial_pruned(),
  ]
  for oi = 0; oi < opts_list.length(); oi = oi + 1 {
    let opts = opts_list[oi]
    for i = 0; i < bad_coords.length(); i = i + 1 {
      let (x, y) = bad_coords[i]
      assert_eq(@input.hit_test_xy(scene, x, y, options=opts), None)
      assert_eq(
        @input.hit_test_xy_with_stats(scene, x, y, options=opts),
        (None, 0),
      )
      assert_eq(@input.hit_test_xy_all(scene, x, y, options=opts), [])
    }
  }

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "dual matrices (W_self vs W_children scroll, nested rotate/scale/origin) and HitTestEntry path" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Outer panel at (100, 100, 200, 200), rotated +90 deg clockwise around its center (100, 100),
  // with scroll_offset = (10, 20) affecting only its descendants.
  let outer = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(220, 220, 220)),
    ),
    rect=@math.Rect::new(100.0, 100.0, 200.0, 200.0),
    transform_origin=@math.Vec2::new(100.0, 100.0),
    local_transform=@math.Transform2D::rotate(@core_math.PI / 2.0),
    scroll_offset=@math.Vec2::new(10.0, 20.0),
  )
  // Inner group scaled 2x at (30, 40) in outer's scrolled content space, with its own scroll (5, 0).
  let inner = scene.create_node(
    visual=@primitive.NodeVisual::container(),
    rect=@math.Rect::new(30.0, 40.0, 80.0, 80.0),
    local_transform=@math.Transform2D::scale(2.0, 2.0),
    scroll_offset=@math.Vec2::new(5.0, 0.0),
  )
  let leaf = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(30, 140, 240)),
    ),
    rect=@math.Rect::new(15.0, 10.0, 20.0, 20.0),
  )

  assert_true(scene.append_child(root, outer))
  assert_true(scene.append_child(outer, inner))
  assert_true(scene.append_child(inner, leaf))
  ignore(scene.flush_frame())

  // Pick a known local point (8, 12) inside leaf and map it to world coordinates.
  let expected_leaf_local = @math.Vec2::new(8.0, 12.0)
  let world_pt = scene.local_to_world_point(leaf, expected_leaf_local).unwrap()

  let hit = @input.hit_test(scene, world_pt).unwrap()
  assert_eq(hit.target(), leaf)
  assert_eq(hit.world_pos(), world_pt)
  assert_true(vec2_approx_eq(hit.local_pos(), expected_leaf_local))
  assert_eq(hit.depth(), 4)
  assert_eq(hit.node_path(), [root, outer, inner, leaf])

  // Verify every HitTestEntry local_pos matches SceneGraph::world_to_local_point.
  let path = hit.path()
  assert_eq(path.length(), 4)
  for i = 0; i < path.length(); i = i + 1 {
    let entry = path[i]
    let expected = scene.world_to_local_point(entry.node(), world_pt).unwrap()
    assert_true(vec2_approx_eq(entry.local_pos(), expected))
  }

  // Verify HitTestResult::path() returns a defensive copy.
  ignore(path.pop())
  assert_eq(hit.path().length(), 4)

  // Spatial-pruned result must match full-tree result identically.
  assert_eq(
    @input.hit_test(scene, world_pt, options=@input.HitTestOptions::spatial_pruned()),
    Some(hit),
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "W_self ClipShape gating: Rect scroll overflow, 4-corner RoundedRect chamfer, VectorPath clip, self Outside stroke" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 1. 4-corner independent RoundedRect clipping scroll container at (100, 100, 200, 200).
  //    TL radius = 40, TR radius = 0 (sharp), BR radius = 25, BL radius = 0 (sharp).
  let radii = @math.CornerRadii::from_corners(40.0, 0.0, 25.0, 0.0)
  let clip_rrect = @math.RoundedRect::new(
    @math.Rect::new(0.0, 0.0, 200.0, 200.0),
    radii,
  )
  let scroller = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(
        @math.Color::from_rgb8(240, 240, 240),
        radii~,
        stroke=Some(
          @primitive.StrokeStyle::solid(
            10.0,
            @math.Color::from_rgb8(40, 40, 40),
            alignment=@primitive.StrokeAlignment::Outside,
          ),
        ),
      ),
      clip=@primitive.ClipShape::rounded_rect(clip_rrect),
    ),
    rect=@math.Rect::new(100.0, 100.0, 200.0, 200.0),
    scroll_offset=@math.Vec2::new(0.0, 50.0),
  )
  // Full-bleed child scrolled up by 50px so its top sits at local y=-20..220 (overflowing both top & bottom).
  let scrolled_child = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(20, 120, 220)),
    ),
    rect=@math.Rect::new(-15.0, 30.0, 230.0, 240.0),
  )
  assert_true(scene.append_child(root, scroller))
  assert_true(scene.append_child(scroller, scrolled_child))

  // 2. Arbitrary VectorPath (diamond) clipping container at (400, 100, 100, 100).
  let diamond_builder = @primitive.VectorPathBuilder::new()
  diamond_builder.move_to(@math.Vec2::new(50.0, 0.0))
  diamond_builder.line_to(@math.Vec2::new(100.0, 50.0))
  diamond_builder.line_to(@math.Vec2::new(50.0, 100.0))
  diamond_builder.line_to(@math.Vec2::new(0.0, 50.0))
  diamond_builder.close()
  let diamond_clip = @primitive.ClipShape::path(diamond_builder.build())

  let path_clipper = scene.create_node(
    visual=@primitive.NodeVisual::container(clip=diamond_clip),
    rect=@math.Rect::new(400.0, 100.0, 100.0, 100.0),
  )
  let diamond_child = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(50, 180, 90)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  assert_true(scene.append_child(root, path_clipper))
  assert_true(scene.append_child(path_clipper, diamond_child))

  ignore(scene.flush_frame())

  let opts_list = [
    @input.HitTestOptions::default(),
    @input.HitTestOptions::spatial_pruned(),
  ]
  for oi = 0; oi < opts_list.length(); oi = oi + 1 {
    let opts = opts_list[oi]

    // Scrolled-out top region of scrolled_child (world y=85 -> scroller local y=-15, outside both clip and 10px Outside stroke):
    // MUST MISS completely (zero false hit on scrolled-out child!).
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(200.0, 85.0), options=opts),
      None,
    )

    // Scroller's Outside stroke region (world (95, 200) -> scroller local (-5, 100)):
    // Outside self.clip so scrolled_child (which covers x=-15..215) is NOT hit,
    // while scroller itself IS hit on its 10px Outside border stroke!
    let border_hit = @input.hit_test(
      scene,
      @math.Vec2::new(95.0, 200.0),
      options=opts,
    ).unwrap()
    assert_eq(border_hit.target(), scroller)

    // Top-left chamfer (world (102, 102) -> scroller local (2, 2), outside r=40 clip):
    // scrolled_child is clipped out! Note: scroller's 10px Outside stroke expands the TL corner outset to r=50,
    // wait: at (2, 2) distance from corner center (40, 40) is sqrt(38^2+38^2)=53.74 > 50, so even scroller misses!
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(102.0, 102.0), options=opts),
      None,
    )

    // Top-right sharp corner (world (298, 102) -> scroller local (198, 2), r=0):
    // Inside clip -> hits scrolled_child!
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(298.0, 102.0), options=opts)
      .unwrap()
      .target(),
      scrolled_child,
    )

    // Bottom-right chamfer (world (298, 298) -> scroller local (198, 198), r=25):
    // Distance from center (175, 175) is sqrt(23^2+23^2)=32.53 > 25 (outside clip -> child NOT hit!),
    // but <= 35 (inside scroller's 10px Outside stroke -> hits scroller, NOT scrolled_child!).
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(298.0, 298.0), options=opts)
      .unwrap()
      .target(),
      scroller,
    )

    // Bottom-left sharp corner (world (102, 298) -> scroller local (2, 198), r=0):
    // Inside clip -> hits scrolled_child!
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(102.0, 298.0), options=opts)
      .unwrap()
      .target(),
      scrolled_child,
    )

    // Diamond VectorPath clip:
    // Center (450, 150) inside diamond -> hits diamond_child.
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(450.0, 150.0), options=opts)
      .unwrap()
      .target(),
      diamond_child,
    )
    // Corner (410, 110) inside child's box rect but outside diamond clip -> MUST MISS!
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(410.0, 110.0), options=opts),
      None,
    )
  }

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "reverse paint order: interleaved negative/zero/positive z_index and same-z_index reverse sibling order" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let make_box = (z : Int32) => scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(100, 100, 100)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
    z_index=z,
  )

  let a = make_box(0)
  let b = make_box(5)
  let c = make_box(-3)
  let d = make_box(0)
  let e = make_box(5)
  let f = make_box(-10)

  // Insertion order: a(0), b(5), c(-3), d(0), e(5), f(-10).
  assert_true(scene.append_child(root, a))
  assert_true(scene.append_child(root, b))
  assert_true(scene.append_child(root, c))
  assert_true(scene.append_child(root, d))
  assert_true(scene.append_child(root, e))
  assert_true(scene.append_child(root, f))
  ignore(scene.flush_frame())

  let pt = @math.Vec2::new(50.0, 50.0)
  let expected_order = [e, b, d, a, c, f]

  for oi = 0; oi < 2; oi = oi + 1 {
    let opts = if oi == 0 {
      @input.HitTestOptions::default()
    } else {
      @input.HitTestOptions::spatial_pruned()
    }
    let top = @input.hit_test(scene, pt, options=opts).unwrap()
    assert_eq(top.target(), e)

    let all = @input.hit_test_all(scene, pt, options=opts)
    let targets = all.map(r => r.target())
    assert_eq(targets, expected_order)
  }

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "visibility false and singular transforms skipped safely without NaN" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let back = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(50, 50, 200)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
    z_index=0,
  )
  // Invisible parent with a visible child above back.
  let hidden_parent = scene.create_node(
    visual=@primitive.NodeVisual::container(),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
    visible=false,
    z_index=10,
  )
  let hidden_child = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 50, 50)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
    visible=true,
  )
  // Singular scale(0, 0) node with child above back.
  let singular_zero = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(10, 10, 10)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
    local_transform=@math.Transform2D::scale(0.0, 0.0),
    z_index=20,
  )
  let singular_zero_child = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(20, 20, 20)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  // Singular rank-1 matrix (a=1, b=2, c=2, d=4 -> det=0) above back.
  let singular_rank1 = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(30, 30, 30)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
    local_transform=@math.Transform2D::from_components(
      1.0, 2.0, 2.0, 4.0, 10.0, 10.0,
    ),
    z_index=30,
  )

  assert_true(scene.append_child(root, back))
  assert_true(scene.append_child(root, hidden_parent))
  assert_true(scene.append_child(hidden_parent, hidden_child))
  assert_true(scene.append_child(root, singular_zero))
  assert_true(scene.append_child(singular_zero, singular_zero_child))
  assert_true(scene.append_child(root, singular_rank1))
  ignore(scene.flush_frame())

  let pt = @math.Vec2::new(40.0, 40.0)
  for oi = 0; oi < 2; oi = oi + 1 {
    let opts = if oi == 0 {
      @input.HitTestOptions::default()
    } else {
      @input.HitTestOptions::spatial_pruned()
    }
    let res = @input.hit_test(scene, pt, options=opts).unwrap()
    assert_eq(res.target(), back)
    assert_true(res.local_pos().is_finite())
    assert_eq(@input.hit_test_all(scene, pt, options=opts).map(r => r.target()), [
      back,
    ])
  }

  // Root invisible skips entire tree.
  assert_true(scene.set_visible(root, false))
  assert_eq(@input.hit_test(scene, pt), None)
  assert_true(scene.set_visible(root, true))

  // Singular root skips entire tree safely without NaN.
  assert_true(
    scene.set_local_transform(root, @math.Transform2D::scale(0.0, 1.0)),
  )
  assert_eq(@input.hit_test(scene, pt), None)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "PointerEvents semantics: Auto, None, BoxNone, BoxOnly" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let backdrop = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 200, 200)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 400.0, 100.0),
    z_index=0,
  )
  assert_true(scene.append_child(root, backdrop))

  // Region 0 [0..100]: Auto parent + Auto child at [25..75].
  let p_auto = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(10, 10, 10)),
      pointer_events=@primitive.PointerEvents::Auto,
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
    z_index=10,
  )
  let c_auto = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(20, 20, 20)),
    ),
    rect=@math.Rect::new(25.0, 25.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, p_auto))
  assert_true(scene.append_child(p_auto, c_auto))

  // Region 1 [100..200]: None parent + Auto child -> entire subtree penetrates to backdrop!
  let p_none = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(30, 30, 30)),
      pointer_events=@primitive.PointerEvents::None,
    ),
    rect=@math.Rect::new(100.0, 0.0, 100.0, 100.0),
    z_index=10,
  )
  let c_none = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(40, 40, 40)),
      pointer_events=@primitive.PointerEvents::Auto,
    ),
    rect=@math.Rect::new(25.0, 25.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, p_none))
  assert_true(scene.append_child(p_none, c_none))

  // Region 2 [200..300]: BoxNone parent + Auto child -> parent penetrates, child hits!
  let p_box_none = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(50, 50, 50)),
      pointer_events=@primitive.PointerEvents::BoxNone,
    ),
    rect=@math.Rect::new(200.0, 0.0, 100.0, 100.0),
    z_index=10,
  )
  let c_box_none = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(60, 60, 60)),
    ),
    rect=@math.Rect::new(25.0, 25.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, p_box_none))
  assert_true(scene.append_child(p_box_none, c_box_none))

  // Region 3 [300..400]: BoxOnly parent + Auto child -> parent hits, child never entered!
  let p_box_only = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(70, 70, 70)),
      pointer_events=@primitive.PointerEvents::BoxOnly,
    ),
    rect=@math.Rect::new(300.0, 0.0, 100.0, 100.0),
    z_index=10,
  )
  let c_box_only = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(80, 80, 80)),
    ),
    rect=@math.Rect::new(25.0, 25.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, p_box_only))
  assert_true(scene.append_child(p_box_only, c_box_only))

  ignore(scene.flush_frame())

  for oi = 0; oi < 2; oi = oi + 1 {
    let opts = if oi == 0 {
      @input.HitTestOptions::default()
    } else {
      @input.HitTestOptions::spatial_pruned()
    }

    // Auto: center hits child, margin hits parent.
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(50.0, 50.0), options=opts)
      .unwrap()
      .target(),
      c_auto,
    )
    assert_eq(
      @input.hit_test_all(scene, @math.Vec2::new(50.0, 50.0), options=opts).map(
        r => r.target(),
      ),
      [c_auto, p_auto, backdrop],
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(10.0, 50.0), options=opts)
      .unwrap()
      .target(),
      p_auto,
    )

    // None: both center and margin fall through to backdrop.
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(150.0, 50.0), options=opts)
      .unwrap()
      .target(),
      backdrop,
    )
    assert_eq(
      @input.hit_test_all(scene, @math.Vec2::new(150.0, 50.0), options=opts).map(
        r => r.target(),
      ),
      [backdrop],
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(110.0, 50.0), options=opts)
      .unwrap()
      .target(),
      backdrop,
    )

    // BoxNone: center hits child (parent excluded from hit_test_all), margin hits backdrop.
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(250.0, 50.0), options=opts)
      .unwrap()
      .target(),
      c_box_none,
    )
    assert_eq(
      @input.hit_test_all(scene, @math.Vec2::new(250.0, 50.0), options=opts).map(
        r => r.target(),
      ),
      [c_box_none, backdrop],
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(210.0, 50.0), options=opts)
      .unwrap()
      .target(),
      backdrop,
    )

    // BoxOnly: center hits parent (child skipped), margin hits parent.
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(350.0, 50.0), options=opts)
      .unwrap()
      .target(),
      p_box_only,
    )
    assert_eq(
      @input.hit_test_all(scene, @math.Vec2::new(350.0, 50.0), options=opts).map(
        r => r.target(),
      ),
      [p_box_only, backdrop],
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(310.0, 50.0), options=opts)
      .unwrap()
      .target(),
      p_box_only,
    )
  }

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "narrow-phase contours: Box rounded/stroke/shadow, Path EvenOdd/NonZero/stroke, TextRun, Image, Container" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 1. Container itself is never hit.
  let container = scene.create_node(
    visual=@primitive.NodeVisual::container(),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, container))

  // 2. Box with Center stroke (width=10 -> outset=5), rounded corners, and huge drop shadow (must NOT expand hit).
  let box_center = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(
        @math.Color::from_rgb8(100, 150, 200),
        radii=@math.CornerRadii::uniform(20.0),
        stroke=Some(
          @primitive.StrokeStyle::solid(
            10.0,
            @math.Color::black(),
            alignment=@primitive.StrokeAlignment::Center,
          ),
        ),
        shadows=[
          @primitive.BoxShadow::new(
            @math.Vec2::new(30.0, 30.0),
            12.0,
            20.0,
            @math.Color::from_rgba8(0, 0, 0, 128),
          ),
        ],
      ),
    ),
    rect=@math.Rect::new(100.0, 100.0, 100.0, 100.0),
  )
  assert_true(scene.append_child(root, box_center))

  // 3. Box with Outside stroke (width=10 -> outset=10) vs Inside stroke (outset=0).
  let box_outside = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(
        @math.Color::from_rgb8(150, 100, 200),
        stroke=Some(
          @primitive.StrokeStyle::solid(
            10.0,
            @math.Color::black(),
            alignment=@primitive.StrokeAlignment::Outside,
          ),
        ),
      ),
    ),
    rect=@math.Rect::new(300.0, 100.0, 80.0, 80.0),
  )
  let box_inside = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(
        @math.Color::from_rgb8(200, 150, 100),
        stroke=Some(
          @primitive.StrokeStyle::solid(
            10.0,
            @math.Color::black(),
            alignment=@primitive.StrokeAlignment::Inside,
          ),
        ),
      ),
    ),
    rect=@math.Rect::new(450.0, 100.0, 80.0, 80.0),
  )
  assert_true(scene.append_child(root, box_outside))
  assert_true(scene.append_child(root, box_inside))

  // 4. Path EvenOdd hollow ring at (100, 300) over a backdrop box to verify hollow penetration.
  let ring_backdrop = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(240, 240, 240)),
    ),
    rect=@math.Rect::new(100.0, 300.0, 100.0, 100.0),
    z_index=0,
  )
  let eo_builder = @primitive.VectorPathBuilder::new(
    fill_rule=@primitive.FillRule::EvenOdd,
  )
  eo_builder.add_rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0))
  eo_builder.add_rect(@math.Rect::new(25.0, 25.0, 50.0, 50.0))
  let path_evenodd = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::filled(
        eo_builder.build(),
        @primitive.Paint::solid(@math.Color::from_rgb8(200, 40, 40)),
      ),
    ),
    rect=@math.Rect::new(100.0, 300.0, 100.0, 100.0),
    z_index=5,
  )
  assert_true(scene.append_child(root, ring_backdrop))
  assert_true(scene.append_child(root, path_evenodd))

  // 5. Path NonZero: same-winding inner square keeps center filled; opposite-winding cuts a hole!
  let nz_same_cmds = make_rect_path(0.0, 0.0, 100.0, 100.0, ccw=false).commands()
  let inner_cw = make_rect_path(25.0, 25.0, 50.0, 50.0, ccw=false).commands()
  for i = 0; i < inner_cw.length(); i = i + 1 {
    nz_same_cmds.push(inner_cw[i])
  }
  let path_nz_filled = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::filled(
        @primitive.VectorPath::new(
          nz_same_cmds,
          fill_rule=@primitive.FillRule::NonZero,
        ),
        @primitive.Paint::solid(@math.Color::from_rgb8(40, 200, 40)),
      ),
    ),
    rect=@math.Rect::new(250.0, 300.0, 100.0, 100.0),
  )

  let nz_hole_cmds = make_rect_path(0.0, 0.0, 100.0, 100.0, ccw=false).commands()
  let inner_ccw = make_rect_path(25.0, 25.0, 50.0, 50.0, ccw=true).commands()
  for i = 0; i < inner_ccw.length(); i = i + 1 {
    nz_hole_cmds.push(inner_ccw[i])
  }
  let path_nz_hole = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::filled(
        @primitive.VectorPath::new(
          nz_hole_cmds,
          fill_rule=@primitive.FillRule::NonZero,
        ),
        @primitive.Paint::solid(@math.Color::from_rgb8(40, 40, 200)),
      ),
    ),
    rect=@math.Rect::new(400.0, 300.0, 100.0, 100.0),
  )
  assert_true(scene.append_child(root, path_nz_filled))
  assert_true(scene.append_child(root, path_nz_hole))

  // 6. Stroked open curved path (fill=None, stroke width=12) at (550, 300).
  let stroke_b = @primitive.VectorPathBuilder::new()
  stroke_b.move_to(@math.Vec2::new(0.0, 50.0))
  stroke_b.quad_to(@math.Vec2::new(50.0, 0.0), @math.Vec2::new(100.0, 50.0))
  let path_stroked = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::stroked(
        stroke_b.build(),
        @primitive.StrokeStyle::solid(12.0, @math.Color::black()),
      ),
    ),
    rect=@math.Rect::new(550.0, 300.0, 100.0, 100.0),
  )
  assert_true(scene.append_child(root, path_stroked))

  // 7. TextRun (visible vs invisible vs transparent-color-with-visible-decoration).
  let text_vis = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(@math.Color::black()),
    ),
    rect=@math.Rect::new(100.0, 450.0, 120.0, 24.0),
  )
  let text_invis = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(@math.Color::transparent()),
    ),
    rect=@math.Rect::new(250.0, 450.0, 120.0, 24.0),
  )
  let text_deco = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(
        @math.Color::transparent(),
        decoration=@primitive.TextDecoration::Underline,
        decoration_color=Some(@math.Color::black()),
      ),
    ),
    rect=@math.Rect::new(400.0, 450.0, 120.0, 24.0),
  )
  assert_true(scene.append_child(root, text_vis))
  assert_true(scene.append_child(root, text_invis))
  assert_true(scene.append_child(root, text_deco))

  // 8. Image (valid with rounded corners vs invalid ImageId::none()).
  let img_valid = scene.create_node(
    visual=@primitive.NodeVisual::from_image(
      @primitive.ImageVisual::new(
        @primitive.ImageId::from_raw(42),
        radii=@math.CornerRadii::uniform(20.0),
      ),
    ),
    rect=@math.Rect::new(100.0, 520.0, 80.0, 80.0),
  )
  let img_invalid = scene.create_node(
    visual=@primitive.NodeVisual::from_image(
      @primitive.ImageVisual::new(@primitive.ImageId::none()),
    ),
    rect=@math.Rect::new(220.0, 520.0, 80.0, 80.0),
  )
  assert_true(scene.append_child(root, img_valid))
  assert_true(scene.append_child(root, img_invalid))

  ignore(scene.flush_frame())

  for oi = 0; oi < 2; oi = oi + 1 {
    let opts = if oi == 0 {
      @input.HitTestOptions::default().with_tolerance(Some(0.1))
    } else {
      @input.HitTestOptions::spatial_pruned().with_tolerance(Some(0.1))
    }

    // Container never hit.
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(25.0, 25.0), options=opts),
      None,
    )

    // Box Center stroke (outset=5): hits at x=96 (-4 local), misses at x=94 (-6 local).
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(96.0, 150.0), options=opts)
      .unwrap()
      .target(),
      box_center,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(94.0, 150.0), options=opts),
      None,
    )
    // Box Center stroke drop shadow at (235, 235) MUST MISS (shadow never expands hit area!).
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(235.0, 235.0), options=opts),
      None,
    )
    // Box Center rounded corner far chamfer (96, 96 -> local (-4, -4), center (20,20), dist=33.94 > 25): MISS!
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(96.0, 96.0), options=opts),
      None,
    )

    // Box Outside stroke (outset=10): hits at x=291 (-9 local), misses at x=289 (-11 local).
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(291.0, 140.0), options=opts)
      .unwrap()
      .target(),
      box_outside,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(289.0, 140.0), options=opts),
      None,
    )

    // Box Inside stroke (outset=0): hits at x=451 (+1 local), misses at x=449 (-1 local).
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(451.0, 140.0), options=opts)
      .unwrap()
      .target(),
      box_inside,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(449.0, 140.0), options=opts),
      None,
    )

    // Path EvenOdd hollow ring: ring body hits path_evenodd, center penetrates to ring_backdrop!
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(112.0, 350.0), options=opts)
      .unwrap()
      .target(),
      path_evenodd,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(150.0, 350.0), options=opts)
      .unwrap()
      .target(),
      ring_backdrop,
    )

    // Path NonZero: same-winding center hits; opposite-winding center misses!
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(300.0, 350.0), options=opts)
      .unwrap()
      .target(),
      path_nz_filled,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(412.0, 350.0), options=opts)
      .unwrap()
      .target(),
      path_nz_hole,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(450.0, 350.0), options=opts),
      None,
    )

    // Stroked open quadratic Bezier: apex is at t=0.5 -> local (50, 25) -> world (600, 325).
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(600.0, 325.0), options=opts)
      .unwrap()
      .target(),
      path_stroked,
    )
    // Inside chord beneath curve at local (50, 45) -> world (600, 345) is >6px from stroke: MISS!
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(600.0, 345.0), options=opts),
      None,
    )

    // TextRun tests.
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(150.0, 462.0), options=opts)
      .unwrap()
      .target(),
      text_vis,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(300.0, 462.0), options=opts),
      None,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(450.0, 462.0), options=opts)
      .unwrap()
      .target(),
      text_deco,
    )

    // Image tests (rounded chamfer misses, interior hits, ImageId::none misses).
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(140.0, 560.0), options=opts)
      .unwrap()
      .target(),
      img_valid,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(101.0, 521.0), options=opts),
      None,
    )
    assert_eq(
      @input.hit_test(scene, @math.Vec2::new(260.0, 560.0), options=opts),
      None,
    )
  }

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "inkless transparent hit targets (opacity=0.0 and BoxVisual fill=None) hit accurately under default mode" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let zero_opacity_hotspot = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::black()),
      opacity=0.0,
    ),
    rect=@math.Rect::new(10.0, 10.0, 80.0, 80.0),
  )
  let empty_fill_hotspot = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::new(fill=@primitive.Paint::None),
    ),
    rect=@math.Rect::new(120.0, 10.0, 80.0, 80.0),
  )
  assert_true(scene.append_child(root, zero_opacity_hotspot))
  assert_true(scene.append_child(root, empty_fill_hotspot))
  ignore(scene.flush_frame())

  // Default mode (use_spatial_index = false) MUST hit both inkless targets!
  assert_eq(
    @input.hit_test(scene, @math.Vec2::new(50.0, 50.0)).unwrap().target(),
    zero_opacity_hotspot,
  )
  assert_eq(
    @input.hit_test(scene, @math.Vec2::new(160.0, 50.0)).unwrap().target(),
    empty_fill_hotspot,
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "1200-node flat canvas spatial pruning: sublinear visited count, exact equivalence, and dirty-frame fallback" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 40 x 30 = 1200 non-overlapping boxes spaced by (25, 25), each 20x20.
  let nodes : Array[@math.SceneNodeId] = Array(capacity=1200)
  for row = 0; row < 30; row = row + 1 {
    for col = 0; col < 40; col = col + 1 {
      let n = scene.create_node(
        visual=@primitive.NodeVisual::from_box(
          @primitive.BoxVisual::solid(@math.Color::from_rgb8(80, 120, 180)),
        ),
        rect=@math.Rect::new(
          col.to_double() * 25.0,
          row.to_double() * 25.0,
          20.0,
          20.0,
        ),
      )
      assert_true(scene.append_child(root, n))
      nodes.push(n)
    }
  }

  // Add an overlapping cluster with DISTINCT z_index on top of cell (5, 5) at (125, 125).
  let distinct_low = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 100, 100)),
    ),
    rect=@math.Rect::new(125.0, 125.0, 20.0, 20.0),
    z_index=3,
  )
  let distinct_high = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(100, 200, 100)),
    ),
    rect=@math.Rect::new(125.0, 125.0, 20.0, 20.0),
    z_index=9,
  )
  assert_true(scene.append_child(root, distinct_low))
  assert_true(scene.append_child(root, distinct_high))

  // Add an overlapping cluster with TIED z_index=4 on top of cell (10, 10) at (250, 250).
  let tied_first = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(100, 100, 200)),
    ),
    rect=@math.Rect::new(250.0, 250.0, 20.0, 20.0),
    z_index=4,
  )
  let tied_second = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 200, 100)),
    ),
    rect=@math.Rect::new(250.0, 250.0, 20.0, 20.0),
    z_index=4,
  )
  assert_true(scene.append_child(root, tied_first))
  assert_true(scene.append_child(root, tied_second))

  ignore(scene.flush_frame())
  assert_false(scene.is_dirty())

  let full_opts = @input.HitTestOptions::default()
  let pruned_opts = @input.HitTestOptions::spatial_pruned()

  // 1. Single early cell (0, 0) at (10, 10): full scan visits nearly all 1204 children;
  //    spatial-pruned visits strictly 2 nodes (root + nodes[0])!
  let pt_cell0 = @math.Vec2::new(10.0, 10.0)
  let (hit_full, vis_full) = @input.hit_test_with_stats(
    scene,
    pt_cell0,
    options=full_opts,
  )
  let (hit_pruned, vis_pruned) = @input.hit_test_with_stats(
    scene,
    pt_cell0,
    options=pruned_opts,
  )
  assert_eq(hit_pruned, hit_full)
  assert_eq(hit_pruned.unwrap().target(), nodes[0])
  assert_eq(vis_pruned, 2)
  assert_true(vis_full > 1000)

  // 2. Empty gap between cells at (22, 22): pruned visits 0 nodes, full visits all 1205!
  let pt_gap = @math.Vec2::new(22.0, 22.0)
  let (gap_full, gap_vis_full) = @input.hit_test_with_stats(
    scene,
    pt_gap,
    options=full_opts,
  )
  let (gap_pruned, gap_vis_pruned) = @input.hit_test_with_stats(
    scene,
    pt_gap,
    options=pruned_opts,
  )
  assert_eq(gap_full, None)
  assert_eq(gap_pruned, None)
  assert_eq(gap_vis_pruned, 0)
  assert_eq(gap_vis_full, 1205)

  // 3. Distinct z_index overlap at (135, 135): exact equivalence for hit_test & hit_test_all.
  let pt_distinct = @math.Vec2::new(135.0, 135.0)
  let (dh_full, _) = @input.hit_test_with_stats(
    scene,
    pt_distinct,
    options=full_opts,
  )
  let (dh_pruned, dh_vis_pruned) = @input.hit_test_with_stats(
    scene,
    pt_distinct,
    options=pruned_opts,
  )
  assert_eq(dh_pruned, dh_full)
  assert_eq(dh_pruned.unwrap().target(), distinct_high)
  assert_eq(dh_vis_pruned, 2)
  assert_eq(
    @input.hit_test_all(scene, pt_distinct, options=pruned_opts),
    @input.hit_test_all(scene, pt_distinct, options=full_opts),
  )
  assert_eq(
    @input.hit_test_all(scene, pt_distinct, options=pruned_opts).map(r => {
      r.target()
    }),
    [distinct_high, distinct_low, nodes[5 * 40 + 5]],
  )

  // 4. Tied z_index overlap at (260, 260): tie broken by reverse insertion order.
  let pt_tied = @math.Vec2::new(260.0, 260.0)
  let (th_full, _) = @input.hit_test_with_stats(
    scene,
    pt_tied,
    options=full_opts,
  )
  let (th_pruned, th_vis_pruned) = @input.hit_test_with_stats(
    scene,
    pt_tied,
    options=pruned_opts,
  )
  assert_eq(th_pruned, th_full)
  assert_eq(th_pruned.unwrap().target(), tied_second)
  assert_eq(th_vis_pruned, 2)
  assert_eq(
    @input.hit_test_all(scene, pt_tied, options=pruned_opts),
    @input.hit_test_all(scene, pt_tied, options=full_opts),
  )
  assert_eq(
    @input.hit_test_all(scene, pt_tied, options=pruned_opts).map(r => r.target()),
    [tied_second, tied_first, nodes[10 * 40 + 10]],
  )

  // 5. Dirty-frame automatic fallback: mutate nodes[0] to (2000, 2000) WITHOUT flush_frame().
  assert_true(
    scene.set_rect(nodes[0], @math.Rect::new(2000.0, 2000.0, 20.0, 20.0)),
  )
  assert_true(scene.is_dirty())

  // Old position (10, 10) must NOT return stale spatial hit, and visited reflects full fallback!
  let (stale_hit, stale_vis) = @input.hit_test_with_stats(
    scene,
    pt_cell0,
    options=pruned_opts,
  )
  assert_eq(stale_hit, None)
  assert_eq(stale_vis, 1205)

  // New position (2010, 2010) MUST hit moved nodes[0] via full-tree fallback with exact local (10, 10)!
  let pt_moved = @math.Vec2::new(2010.0, 2010.0)
  let (moved_hit, moved_vis) = @input.hit_test_with_stats(
    scene,
    pt_moved,
    options=pruned_opts,
  )
  assert_eq(moved_hit.unwrap().target(), nodes[0])
  assert_eq(moved_hit.unwrap().local_pos(), @math.Vec2::new(10.0, 10.0))
  assert_true(moved_vis > 1000)

  // After flush_frame(), pruned query at new position returns to O(log N) visited == 2!
  ignore(scene.flush_frame())
  assert_false(scene.is_dirty())
  let (post_hit, post_vis) = @input.hit_test_with_stats(
    scene,
    pt_moved,
    options=pruned_opts,
  )
  assert_eq(post_hit.unwrap().target(), nodes[0])
  assert_eq(post_vis, 2)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "differential full-tree vs spatial-pruned equivalence across complex nested scene grid" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Root itself has a background BoxVisual to verify root-self hits in pruned mode too.
  assert_true(
    scene.set_rect(root, @math.Rect::new(0.0, 0.0, 300.0, 300.0)),
  )
  assert_true(
    scene.set_visual(
      root,
      @primitive.NodeVisual::from_box(
        @primitive.BoxVisual::solid(@math.Color::from_rgb8(250, 250, 250)),
      ),
    ),
  )

  let clip_rrect = @math.RoundedRect::new(
    @math.Rect::new(0.0, 0.0, 180.0, 180.0),
    @math.CornerRadii::from_corners(35.0, 15.0, 35.0, 0.0),
  )
  let scroller = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(
        @math.Color::from_rgb8(210, 220, 230),
        radii=@math.CornerRadii::from_corners(35.0, 15.0, 35.0, 0.0),
        stroke=Some(
          @primitive.StrokeStyle::solid(
            8.0,
            @math.Color::black(),
            alignment=@primitive.StrokeAlignment::Outside,
          ),
        ),
      ),
      clip=@primitive.ClipShape::rounded_rect(clip_rrect),
    ),
    rect=@math.Rect::new(40.0, 40.0, 180.0, 180.0),
    scroll_offset=@math.Vec2::new(15.0, 25.0),
    z_index=2,
  )
  let child_a = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(220, 80, 80)),
    ),
    rect=@math.Rect::new(0.0, 10.0, 120.0, 120.0),
    z_index=1,
  )
  let child_box_none = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(80, 220, 80)),
      pointer_events=@primitive.PointerEvents::BoxNone,
    ),
    rect=@math.Rect::new(50.0, 50.0, 120.0, 120.0),
    z_index=5,
  )
  let grand_child = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(80, 80, 220)),
    ),
    rect=@math.Rect::new(20.0, 20.0, 60.0, 60.0),
  )
  let child_box_only = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 150, 50)),
      pointer_events=@primitive.PointerEvents::BoxOnly,
    ),
    rect=@math.Rect::new(90.0, 110.0, 80.0, 80.0),
    z_index=3,
  )
  let ignored_child = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(0, 0, 0)),
    ),
    rect=@math.Rect::new(10.0, 10.0, 40.0, 40.0),
  )
  let none_layer = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(10, 10, 10)),
      pointer_events=@primitive.PointerEvents::None,
    ),
    rect=@math.Rect::new(20.0, 20.0, 240.0, 240.0),
    z_index=50,
  )

  assert_true(scene.append_child(root, scroller))
  assert_true(scene.append_child(scroller, child_a))
  assert_true(scene.append_child(scroller, child_box_none))
  assert_true(scene.append_child(child_box_none, grand_child))
  assert_true(scene.append_child(scroller, child_box_only))
  assert_true(scene.append_child(child_box_only, ignored_child))
  assert_true(scene.append_child(root, none_layer))
  ignore(scene.flush_frame())

  let full_opts = @input.HitTestOptions::default()
  let pruned_opts = @input.HitTestOptions::spatial_pruned()

  // Sample 10x10 = 100 world points across [-10..310]^2, covering root, outside stroke,
  // rounded corners, scrolled children, BoxNone, BoxOnly, None, and out-of-bounds.
  for gy = 0; gy < 10; gy = gy + 1 {
    for gx = 0; gx < 10; gx = gx + 1 {
      let x = -10.0 + gx.to_double() * 34.0
      let y = -10.0 + gy.to_double() * 34.0
      let pt = @math.Vec2::new(x, y)
      assert_eq(
        @input.hit_test(scene, pt, options=pruned_opts),
        @input.hit_test(scene, pt, options=full_opts),
      )
      assert_eq(
        @input.hit_test_all(scene, pt, options=pruned_opts),
        @input.hit_test_all(scene, pt, options=full_opts),
      )
    }
  }

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "adversarial boundaries: zero-size negative-coord Path, nested clips, detached subtrees, extreme z_index, -0.0 xy" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 1. Free-form Path node with zero layout box size (`Rect::empty()`) positioned via local_transform and negative local coordinates.
  let neg_path = make_rect_path(-30.0, -30.0, 60.0, 60.0)
  let path_node = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::filled(
        neg_path,
        @primitive.Paint::solid(@math.Color::from_rgb8(255, 100, 0)),
      ),
    ),
    rect=@math.Rect::empty(),
    local_transform=@math.Transform2D::translate(50.0, 50.0),
  )
  assert_true(scene.append_child(root, path_node))

  // 2. Nested clips: grandparent Rect clip + parent RoundedRect clip + scroll.
  let gp = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0)),
    ),
    rect=@math.Rect::new(200.0, 0.0, 100.0, 100.0),
  )
  let parent = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rounded_rect(
        @math.RoundedRect::uniform(@math.Rect::new(0.0, 0.0, 120.0, 120.0), 30.0),
      ),
    ),
    rect=@math.Rect::new(20.0, 20.0, 120.0, 120.0),
    scroll_offset=@math.Vec2::new(10.0, 10.0),
  )
  let nested_leaf = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(0, 180, 180)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 150.0, 150.0),
  )
  assert_true(scene.append_child(root, gp))
  assert_true(scene.append_child(gp, parent))
  assert_true(scene.append_child(parent, nested_leaf))

  // 3. Detached node (never attached to root) must never be hit.
  let detached = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::black()),
    ),
    rect=@math.Rect::new(400.0, 0.0, 100.0, 100.0),
  )
  ignore(detached)

  // 4. Extreme Int32 z_index ordering without overflow.
  let z_min = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(10, 10, 10)),
    ),
    rect=@math.Rect::new(550.0, 0.0, 60.0, 60.0),
    z_index=-2147483648,
  )
  let z_max = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(240, 240, 240)),
    ),
    rect=@math.Rect::new(550.0, 0.0, 60.0, 60.0),
    z_index=2147483647,
  )
  assert_true(scene.append_child(root, z_max))
  assert_true(scene.append_child(root, z_min))

  ignore(scene.flush_frame())

  for oi = 0; oi < 2; oi = oi + 1 {
    let opts = if oi == 0 {
      @input.HitTestOptions::default()
    } else {
      @input.HitTestOptions::spatial_pruned()
    }

    // Zero-size negative-coord Path hits at world (30, 30) -> local (-20, -20).
    let (phit, pvis) = @input.hit_test_xy_with_stats(
      scene,
      30.0,
      30.0,
      options=opts,
    )
    assert_eq(phit.unwrap().target(), path_node)
    assert_eq(phit.unwrap().local_pos(), @math.Vec2::new(-20.0, -20.0))
    assert_true(pvis >= 2)

    // Nested clips:
    // World (222, 22) -> inside gp [200..300]x[0..100], parent local (2, 2) outside r=30 chamfer -> MISS!
    assert_eq(@input.hit_test_xy(scene, 222.0, 22.0, options=opts), None)
    // World (310, 60) -> inside parent [220..340]x[20..140], but OUTSIDE gp [200..300] -> MISS!
    assert_eq(@input.hit_test_xy(scene, 310.0, 60.0, options=opts), None)
    // World (260, 60) -> inside BOTH gp and parent -> hits nested_leaf!
    assert_eq(
      @input.hit_test_xy(scene, 260.0, 60.0, options=opts).unwrap().target(),
      nested_leaf,
    )

    // Detached node never hit.
    assert_eq(@input.hit_test_xy(scene, 450.0, 50.0, options=opts), None)

    // Extreme Int32 z_index ordering.
    assert_eq(
      @input.hit_test_xy_all(scene, 580.0, 30.0, options=opts).map(r => {
        r.target()
      }),
      [z_max, z_min],
    )
  }

  // -0.0 coordinates canonicalize cleanly to +0.0.
  let zero_box = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::black()),
    ),
    rect=@math.Rect::new(-10.0, -10.0, 20.0, 20.0),
  )
  assert_true(scene.append_child(root, zero_box))
  let neg_zero_hit = @input.hit_test_xy(scene, -0.0, -0.0).unwrap()
  assert_eq(neg_zero_hit.target(), zero_box)
  assert_eq(neg_zero_hit.world_pos(), @math.Vec2::zero())

  // Detaching path_node without flush_frame (dirty frame) must immediately stop hitting it even with spatial_pruned!
  assert_true(scene.remove_child(root, path_node))
  assert_true(scene.is_dirty())
  assert_eq(
    @input.hit_test_xy(
      scene,
      30.0,
      30.0,
      options=@input.HitTestOptions::spatial_pruned(),
    ),
    None,
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
