///|
fn rp_approx_eq(a : Double, b : Double, eps? : Double = 1.0e-9) -> Bool {
  (a - b).abs() <= eps
}

///|
fn rp_rect_approx_eq(
  a : @math.Rect,
  b : @math.Rect,
  eps? : Double = 1.0e-7,
) -> Bool {
  rp_approx_eq(a.x(), b.x(), eps~) &&
  rp_approx_eq(a.y(), b.y(), eps~) &&
  rp_approx_eq(a.width(), b.width(), eps~) &&
  rp_approx_eq(a.height(), b.height(), eps~)
}

///|
fn rp_transform_approx_eq(
  a : @math.Transform2D,
  b : @math.Transform2D,
  eps? : Double = 1.0e-9,
) -> Bool {
  rp_approx_eq(a.a(), b.a(), eps~) &&
  rp_approx_eq(a.b(), b.b(), eps~) &&
  rp_approx_eq(a.c(), b.c(), eps~) &&
  rp_approx_eq(a.d(), b.d(), eps~) &&
  rp_approx_eq(a.tx(), b.tx(), eps~) &&
  rp_approx_eq(a.ty(), b.ty(), eps~)
}

///|
fn rp_solid_box(r : Int32, g : Int32, b : Int32) -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(@math.Color::from_rgb8(r, g, b)),
  )
}

///|
fn rp_assert_wire_roundtrip(frame : @display_list.DisplayFrame) -> Unit raise {
  assert_eq(@display_list.validate_stack_balance(frame.ops()), Ok(()))
  assert_true(frame.is_stack_balanced())
  let wire = @display_list.encode_frame(frame)
  assert_eq(wire.length() % 8, 0)
  assert_eq(@display_list.validate_frame_view(wire[:]), Ok(frame.op_count()))
  assert_eq(@display_list.decode_frame(wire), Ok(frame))
}

///|
#derive(Eq, Debug)
priv enum RpClipTag {
  RectClip
  RoundedRectClip
  PathClip
}

///|
#derive(Eq, Debug)
priv struct RpLayerInfo {
  opacity : Double
  blend_mode : @primitive.BlendMode
}

///|
priv struct RpDrawEvent {
  world_rect : @math.Rect
  world_transform : @math.Transform2D
  paint : @primitive.Paint
  active_clips : Array[RpClipTag]
  active_layers : Array[RpLayerInfo]
}

///|
priv struct RpInterpreted {
  draws : Array[RpDrawEvent]
  total_draw_ops : Int32
}

///|
fn rp_interpret(ops : Array[@display_list.RenderOp]) -> RpInterpreted {
  let t_stack : Array[@math.Transform2D] = [@math.Transform2D::identity()]
  let clip_stack : Array[RpClipTag] = []
  let layer_stack : Array[RpLayerInfo] = []
  let draws : Array[RpDrawEvent] = []
  let mut total_draw_ops : Int32 = 0

  for i = 0; i < ops.length(); i = i + 1 {
    let cur = t_stack[t_stack.length() - 1]
    match ops[i] {
      @display_list.RenderOp::PushTransform(t) => t_stack.push(cur.mul(t))
      @display_list.RenderOp::PopTransform => ignore(t_stack.pop())
      @display_list.RenderOp::PushClipRect(_) =>
        clip_stack.push(RpClipTag::RectClip)
      @display_list.RenderOp::PushClipRoundedRect(_) =>
        clip_stack.push(RpClipTag::RoundedRectClip)
      @display_list.RenderOp::PushClipPath(_) =>
        clip_stack.push(RpClipTag::PathClip)
      @display_list.RenderOp::PopClip => ignore(clip_stack.pop())
      @display_list.RenderOp::PushOpacityLayer(opacity~, blend_mode~, ..) =>
        layer_stack.push({ opacity, blend_mode })
      @display_list.RenderOp::PopOpacityLayer => ignore(layer_stack.pop())
      @display_list.RenderOp::DrawRectFill(r, paint) => {
        total_draw_ops = total_draw_ops + 1
        draws.push({
          world_rect: cur.transform_rect_aabb(r),
          world_transform: cur,
          paint,
          active_clips: clip_stack.copy(),
          active_layers: layer_stack.copy(),
        })
      }
      @display_list.RenderOp::DrawRoundedRectFill(rr, paint) => {
        total_draw_ops = total_draw_ops + 1
        draws.push({
          world_rect: cur.transform_rect_aabb(rr.rect()),
          world_transform: cur,
          paint,
          active_clips: clip_stack.copy(),
          active_layers: layer_stack.copy(),
        })
      }
      @display_list.RenderOp::DrawRectStroke(_, _)
      | @display_list.RenderOp::DrawRoundedRectStroke(_, _)
      | @display_list.RenderOp::DrawBoxShadow(_, _)
      | @display_list.RenderOp::DrawPathFill(_, _)
      | @display_list.RenderOp::DrawPathStroke(_, _)
      | @display_list.RenderOp::DrawTextRun(..)
      | @display_list.RenderOp::DrawImage(..) =>
        total_draw_ops = total_draw_ops + 1
    }
  }
  { draws, total_draw_ops }
}

///|
test "REQ-04: DisplayListConfig plane API, pixel_snap preservation, single-plane exact equivalence, and wire roundtrip" {
  // Config constructors & accessors.
  let def = @display_list.DisplayListConfig::default()
  assert_eq(def.pixel_snap_scale(), None)
  assert_eq(def.plane(), None)

  let c_new_empty = @display_list.DisplayListConfig::new()
  assert_eq(c_new_empty, def)

  let c_new_both = @display_list.DisplayListConfig::new(
    pixel_snap_scale=Some(2.0),
    plane=Some(-5),
  )
  assert_eq(c_new_both.pixel_snap_scale(), Some(2.0))
  assert_eq(c_new_both.plane(), Some(-5))

  // Invalid pixel_snap_scale is sanitized while plane is preserved.
  let c_bad_scale = @display_list.DisplayListConfig::new(
    pixel_snap_scale=Some(-1.0),
    plane=Some(3),
  )
  assert_eq(c_bad_scale.pixel_snap_scale(), None)
  assert_eq(c_bad_scale.plane(), Some(3))

  // Chaining with_pixel_snap and with_plane preserves scale and updates plane.
  let c_snap = @display_list.DisplayListConfig::with_pixel_snap(2.0)
  assert_eq(c_snap.pixel_snap_scale(), Some(2.0))
  assert_eq(c_snap.plane(), None)
  let c_snap_p1 = c_snap.with_plane(Some(1))
  assert_eq(c_snap_p1.pixel_snap_scale(), Some(2.0))
  assert_eq(c_snap_p1.plane(), Some(1))
  let c_snap_none = c_snap_p1.with_plane(None)
  assert_eq(c_snap_none, c_snap)

  // Single-plane full-tree equivalence across all primitive kinds & states.
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let container = scene.create_node(
    visual=@primitive.NodeVisual::container(
      opacity=0.8,
      blend_mode=@primitive.BlendMode::Multiply,
      clip=@primitive.ClipShape::rounded_rect(
        @math.RoundedRect::uniform(
          @math.Rect::new(0.0, 0.0, 400.0, 300.0),
          12.0,
        ),
      ),
    ),
    rect=@math.Rect::new(20.5, 30.25, 400.0, 300.0),
    scroll_offset=@math.Vec2::new(4.0, 6.0),
  )
  assert_true(scene.append_child(root, container))

  let box_node = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::new(
        fill=@primitive.Paint::solid(@math.Color::from_rgb8(200, 60, 40)),
        stroke=Some(
          @primitive.StrokeStyle::solid(2.0, @math.Color::from_rgb8(10, 10, 10)),
        ),
        radii=@math.CornerRadii::uniform(6.0),
        shadows=[
          @primitive.BoxShadow::new(
            @math.Vec2::new(2.0, 4.0),
            6.0,
            1.0,
            @math.Color::from_rgba8(0, 0, 0, 80),
          ),
          @primitive.BoxShadow::new(
            @math.Vec2::new(0.0, 1.0),
            2.0,
            0.0,
            @math.Color::from_rgba8(255, 255, 255, 60),
            inset=true,
          ),
        ],
      ),
    ),
    rect=@math.Rect::new(10.0, 15.0, 80.0, 50.0),
  )
  assert_true(scene.append_child(container, box_node))

  let pb = @primitive.VectorPathBuilder::new()
  pb.move_to(@math.Vec2::new(0.0, 0.0))
  pb.line_to(@math.Vec2::new(40.0, 0.0))
  pb.line_to(@math.Vec2::new(20.0, 35.0))
  pb.close()
  let path_node = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::new(
        pb.build(),
        fill=@primitive.Paint::solid(@math.Color::from_rgb8(40, 180, 90)),
        stroke=Some(@primitive.StrokeStyle::solid(1.5, @math.Color::white())),
      ),
    ),
    rect=@math.Rect::new(110.0, 20.0, 40.0, 35.0),
  )
  assert_true(scene.append_child(container, path_node))

  let text_node = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(@math.Color::white()),
    ),
  )
  assert_true(
    scene.apply_layout(
      text_node,
      @math.Rect::new(10.0, 90.0, 120.0, 24.0),
      first_baseline=Some(18.0),
      shaped_text=@primitive.ShapedTextId::from_raw(77),
    ),
  )
  assert_true(scene.append_child(container, text_node))

  let img_node = scene.create_node(
    visual=@primitive.NodeVisual::from_image(
      @primitive.ImageVisual::new(
        @primitive.ImageId::from_raw(55),
        source_rect=Some(@math.Rect::new(0.0, 0.0, 32.0, 32.0)),
        fit=@primitive.ImageFit::Cover,
        radii=@math.CornerRadii::uniform(4.0),
      ),
    ),
    rect=@math.Rect::new(160.0, 90.0, 64.0, 48.0),
  )
  assert_true(scene.append_child(container, img_node))

  let dmg = scene.flush_frame()
  assert_true(dmg.length() > 0)

  // Unsnapped exact equality between full-tree and BASE_PLANE.
  let full_unsnapped = @display_list.build_display_list(scene, dmg)
  let plane0_unsnapped = @display_list.build_display_list_for_plane(
    scene,
    @scene.BASE_PLANE,
    dmg,
  )
  assert_eq(plane0_unsnapped, full_unsnapped)
  assert_true(plane0_unsnapped.op_count() > 0)
  rp_assert_wire_roundtrip(plane0_unsnapped)

  // Snapped exact equality, AND build_display_list_for_plane overrides any
  // pre-existing plane on config while keeping pixel_snap_scale intact.
  let full_snapped = @display_list.build_display_list(
    scene,
    dmg,
    config=c_snap,
  )
  let (plane0_snapped, stats0) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    @scene.BASE_PLANE,
    dmg,
    config=c_snap.with_plane(Some(99)),
  )
  assert_eq(plane0_snapped, full_snapped)
  assert_true(plane0_snapped.is_pixel_snapped())
  assert_true(stats0.visited_nodes() > 0)
  // Config-driven plane filtering matches the dedicated *_for_plane entry points.
  let (plane0_via_cfg, stats0_via_cfg) = @display_list.build_display_list_with_stats(
    scene,
    dmg,
    config=c_snap.with_plane(Some(@scene.BASE_PLANE)),
  )
  assert_eq(plane0_via_cfg, plane0_snapped)
  assert_eq(stats0_via_cfg, stats0)
  rp_assert_wire_roundtrip(plane0_snapped)

  scene.dispose()
  ignore(scene.drain_retired_shaped_texts())
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05: multi-plane isolation, z_index paint order, overflow planes, and wire roundtrip" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let vp = @math.Rect::new(0.0, 0.0, 800.0, 600.0)

  // Interleaved planes with distinct z_index values under the same parent.
  let p0_high = scene.create_node(
    visual=rp_solid_box(200, 10, 10),
    rect=@math.Rect::new(10.0, 10.0, 40.0, 40.0),
    z_index=10,
  )
  let p1_first = scene.create_node(
    visual=rp_solid_box(10, 200, 10),
    rect=@math.Rect::new(20.0, 20.0, 40.0, 40.0),
    z_index=5,
    plane=Some(1),
  )
  let p1_low = scene.create_node(
    visual=rp_solid_box(10, 100, 10),
    rect=@math.Rect::new(30.0, 30.0, 40.0, 40.0),
    z_index=-2,
    plane=Some(1),
  )
  let p1_second_same_z = scene.create_node(
    visual=rp_solid_box(10, 250, 10),
    rect=@math.Rect::new(40.0, 40.0, 40.0, 40.0),
    z_index=5,
    plane=Some(1),
  )
  let p0_low = scene.create_node(
    visual=rp_solid_box(100, 10, 10),
    rect=@math.Rect::new(50.0, 50.0, 40.0, 40.0),
    z_index=-5,
  )
  // Overflow planes (bit 63): negative, >= 63, and Int32 extremes.
  let p_neg = scene.create_node(
    visual=rp_solid_box(10, 10, 200),
    rect=@math.Rect::new(60.0, 60.0, 40.0, 40.0),
    plane=Some(-7),
  )
  let p_63 = scene.create_node(
    visual=rp_solid_box(200, 200, 10),
    rect=@math.Rect::new(70.0, 70.0, 40.0, 40.0),
    plane=Some(63),
  )
  let p_64 = scene.create_node(
    visual=rp_solid_box(200, 10, 200),
    rect=@math.Rect::new(80.0, 80.0, 40.0, 40.0),
    plane=Some(64),
  )
  let p_max = scene.create_node(
    visual=rp_solid_box(10, 200, 200),
    rect=@math.Rect::new(90.0, 90.0, 40.0, 40.0),
    plane=Some(2147483647),
  )
  let p_min = scene.create_node(
    visual=rp_solid_box(128, 128, 128),
    rect=@math.Rect::new(100.0, 100.0, 40.0, 40.0),
    plane=Some(-2147483648),
  )

  for n in [
    p0_high, p1_first, p1_low, p1_second_same_z, p0_low, p_neg, p_63, p_64,
    p_max, p_min,
  ] {
    assert_true(scene.append_child(root, n))
  }
  ignore(scene.flush_frame_by_plane(viewport=vp))

  // Plane 0: exact paint order [p0_low (-5), p0_high (10)].
  let f0 = @display_list.build_display_list_for_plane(scene, 0, [vp])
  rp_assert_wire_roundtrip(f0)
  let i0 = rp_interpret(f0.ops())
  assert_eq(i0.draws.length(), 2)
  assert_eq(
    i0.draws[0].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(100, 10, 10)),
  )
  assert_eq(
    i0.draws[1].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(200, 10, 10)),
  )

  // Plane 1: exact paint order [p1_low (-2), p1_first (5), p1_second_same_z (5)].
  let f1 = @display_list.build_display_list_for_plane(scene, 1, [vp])
  rp_assert_wire_roundtrip(f1)
  let i1 = rp_interpret(f1.ops())
  assert_eq(i1.draws.length(), 3)
  assert_eq(
    i1.draws[0].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(10, 100, 10)),
  )
  assert_eq(
    i1.draws[1].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(10, 200, 10)),
  )
  assert_eq(
    i1.draws[2].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(10, 250, 10)),
  )

  // Overflow planes sharing bit 63 must strictly isolate from one another.
  let overflow_cases : Array[(Int32, @math.Color)] = [
    (-7, @math.Color::from_rgb8(10, 10, 200)),
    (63, @math.Color::from_rgb8(200, 200, 10)),
    (64, @math.Color::from_rgb8(200, 10, 200)),
    (2147483647, @math.Color::from_rgb8(10, 200, 200)),
    (-2147483648, @math.Color::from_rgb8(128, 128, 128)),
  ]
  for entry in overflow_cases {
    let (plane, color) = entry
    let fp = @display_list.build_display_list_for_plane(scene, plane, [vp])
    rp_assert_wire_roundtrip(fp)
    let ip = rp_interpret(fp.ops())
    assert_eq(ip.draws.length(), 1)
    assert_eq(ip.draws[0].paint, @primitive.Paint::solid(color))
  }

  // Absent overflow plane 65 shares bit 63, enters root, emits nothing, and rolls back cleanly.
  let f_absent_ov = @display_list.build_display_list_for_plane(scene, 65, [vp])
  rp_assert_wire_roundtrip(f_absent_ov)
  assert_true(f_absent_ov.has_damage())
  assert_false(f_absent_ov.has_ops())
  assert_eq(f_absent_ov.op_count(), 0)

  // Absent precise plane 2 is pruned in O(1) at root.
  let (f_absent_p2, s_absent_p2) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    2,
    [vp],
  )
  rp_assert_wire_roundtrip(f_absent_p2)
  assert_true(f_absent_p2.has_damage())
  assert_false(f_absent_p2.has_ops())
  assert_eq(s_absent_p2.visited_nodes(), 0)
  assert_eq(s_absent_p2.culled_subtrees(), 1)

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05 & R-03: non-target ancestors with transform/origin/scroll/all clips/opacity/blend preserve stack balance and exact geometry" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let vp = @math.Rect::new(0.0, 0.0, 1000.0, 1000.0)

  let tri_pb = @primitive.VectorPathBuilder::new()
  tri_pb.move_to(@math.Vec2::new(0.0, 0.0))
  tri_pb.line_to(@math.Vec2::new(180.0, 0.0))
  tri_pb.line_to(@math.Vec2::new(90.0, 140.0))
  tri_pb.close()
  let tri_clip = @primitive.ClipShape::path(tri_pb.build())

  // Three nested plane-0 ancestors, each carrying its own plane-0 box visual
  // PLUS transform/origin, scroll, all 3 clip kinds, and opacity/blend layers.
  let outer = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(80, 20, 20)),
      opacity=0.7,
      blend_mode=@primitive.BlendMode::Multiply,
      clip=@primitive.ClipShape::rounded_rect(
        @math.RoundedRect::uniform(
          @math.Rect::new(0.0, 0.0, 400.0, 300.0),
          16.0,
        ),
      ),
    ),
    rect=@math.Rect::new(30.0, 40.0, 400.0, 300.0),
    local_transform=@math.Transform2D::rotate(0.35).mul(
      @math.Transform2D::scale(1.25, 0.9),
    ),
    transform_origin=@math.Vec2::new(50.0, 25.0),
    scroll_offset=@math.Vec2::new(12.0, 18.0),
  )
  let mid_rect = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(20, 80, 20)),
      opacity=0.85,
      blend_mode=@primitive.BlendMode::Screen,
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 250.0, 200.0)),
    ),
    rect=@math.Rect::new(20.0, 15.0, 250.0, 200.0),
    scroll_offset=@math.Vec2::new(5.0, 7.0),
  )
  let mid_path = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(20, 20, 80)),
      clip=tri_clip,
    ),
    rect=@math.Rect::new(10.0, 12.0, 180.0, 140.0),
  )
  let overlay_color = @math.Color::from_rgb8(240, 200, 30)
  let overlay_leaf = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(overlay_color),
    ),
    rect=@math.Rect::new(15.0, 20.0, 60.0, 40.0),
    local_transform=@math.Transform2D::translate(4.0, 6.0),
    plane=Some(1),
  )

  assert_true(scene.append_child(root, outer))
  assert_true(scene.append_child(outer, mid_rect))
  assert_true(scene.append_child(mid_rect, mid_path))
  assert_true(scene.append_child(mid_path, overlay_leaf))
  ignore(scene.flush_frame_by_plane(viewport=vp))

  // Build plane 1 display list: ancestors must wrap overlay_leaf without emitting
  // their own plane-0 box fills.
  let frame1 = @display_list.build_display_list_for_plane(scene, 1, [vp])
  rp_assert_wire_roundtrip(frame1)
  let interp1 = rp_interpret(frame1.ops())
  assert_eq(interp1.total_draw_ops, 1)
  assert_eq(interp1.draws.length(), 1)
  let draw = interp1.draws[0]
  assert_eq(draw.paint, @primitive.Paint::solid(overlay_color))

  // Geometry must match SceneGraph ground truth to floating-point precision.
  let expected_w_self = scene.world_self_transform(overlay_leaf).unwrap()
  let expected_world_rect = scene
    .local_to_world_rect(overlay_leaf, @math.Rect::new(0.0, 0.0, 60.0, 40.0))
    .unwrap()
  assert_true(rp_transform_approx_eq(draw.world_transform, expected_w_self))
  assert_true(rp_rect_approx_eq(draw.world_rect, expected_world_rect))
  assert_eq(draw.active_clips, [
    RpClipTag::RoundedRectClip,
    RpClipTag::RectClip,
    RpClipTag::PathClip,
  ])
  assert_eq(draw.active_layers, [
    { opacity: 0.7, blend_mode: @primitive.BlendMode::Multiply },
    { opacity: 0.85, blend_mode: @primitive.BlendMode::Screen },
  ])

  // Compare against a single-plane reference scene with pure-container ancestors.
  let ref_scene = @scene.SceneGraph::new(rt)
  let ref_root = ref_scene.root()
  let ref_outer = ref_scene.create_node(
    visual=@primitive.NodeVisual::container(
      opacity=0.7,
      blend_mode=@primitive.BlendMode::Multiply,
      clip=@primitive.ClipShape::rounded_rect(
        @math.RoundedRect::uniform(
          @math.Rect::new(0.0, 0.0, 400.0, 300.0),
          16.0,
        ),
      ),
    ),
    rect=@math.Rect::new(30.0, 40.0, 400.0, 300.0),
    local_transform=@math.Transform2D::rotate(0.35).mul(
      @math.Transform2D::scale(1.25, 0.9),
    ),
    transform_origin=@math.Vec2::new(50.0, 25.0),
    scroll_offset=@math.Vec2::new(12.0, 18.0),
  )
  let ref_mid_rect = ref_scene.create_node(
    visual=@primitive.NodeVisual::container(
      opacity=0.85,
      blend_mode=@primitive.BlendMode::Screen,
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 250.0, 200.0)),
    ),
    rect=@math.Rect::new(20.0, 15.0, 250.0, 200.0),
    scroll_offset=@math.Vec2::new(5.0, 7.0),
  )
  let ref_mid_path = ref_scene.create_node(
    visual=@primitive.NodeVisual::container(clip=tri_clip),
    rect=@math.Rect::new(10.0, 12.0, 180.0, 140.0),
  )
  let ref_leaf = ref_scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(overlay_color),
    ),
    rect=@math.Rect::new(15.0, 20.0, 60.0, 40.0),
    local_transform=@math.Transform2D::translate(4.0, 6.0),
  )
  assert_true(ref_scene.append_child(ref_root, ref_outer))
  assert_true(ref_scene.append_child(ref_outer, ref_mid_rect))
  assert_true(ref_scene.append_child(ref_mid_rect, ref_mid_path))
  assert_true(ref_scene.append_child(ref_mid_path, ref_leaf))
  ignore(ref_scene.flush_frame(viewport=vp))
  let ref_frame = @display_list.build_display_list(ref_scene, [vp])
  let ref_interp = rp_interpret(ref_frame.ops())
  assert_eq(ref_interp.draws.length(), 1)
  assert_true(
    rp_transform_approx_eq(
      draw.world_transform,
      ref_interp.draws[0].world_transform,
    ),
  )
  assert_true(
    rp_rect_approx_eq(draw.world_rect, ref_interp.draws[0].world_rect),
  )
  assert_eq(draw.active_clips, ref_interp.draws[0].active_clips)
  assert_eq(draw.active_layers, ref_interp.draws[0].active_layers)
  ref_scene.dispose()

  // Interleaved alternating planes: root(0) -> outer(0) -> mid_rect(0) -> mid_path(0) -> overlay_leaf(1)
  // Add a plane-0 child under overlay_leaf (with clip/scroll on overlay_leaf) and a plane-1 grandchild under that!
  assert_true(
    scene.set_visual(
      overlay_leaf,
      @primitive.NodeVisual::from_box(
        @primitive.BoxVisual::solid(overlay_color),
        opacity=0.9,
        clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 60.0, 40.0)),
      ),
    ),
  )
  assert_true(scene.set_scroll_offset(overlay_leaf, @math.Vec2::new(2.0, 3.0)))
  let nested_p0 = scene.create_node(
    visual=rp_solid_box(50, 150, 220),
    rect=@math.Rect::new(5.0, 5.0, 30.0, 20.0),
    plane=Some(0),
  )
  assert_true(scene.append_child(overlay_leaf, nested_p0))
  ignore(scene.flush_frame_by_plane(viewport=vp))

  // Plane 1: overlay_leaf emits self, but nested_p0 is plane 0 so overlay_leaf's
  // child clip/scroll must roll back cleanly (only 3 ancestor clips, not 4!).
  let f1_with_p0_child = @display_list.build_display_list_for_plane(scene, 1, [
    vp,
  ])
  rp_assert_wire_roundtrip(f1_with_p0_child)
  let i1_c = rp_interpret(f1_with_p0_child.ops())
  assert_eq(i1_c.draws.length(), 1)
  let mut clip_push_count = 0
  for op in f1_with_p0_child.ops() {
    match op {
      @display_list.RenderOp::PushClipRect(_)
      | @display_list.RenderOp::PushClipRoundedRect(_)
      | @display_list.RenderOp::PushClipPath(_) =>
        clip_push_count = clip_push_count + 1
      _ => ()
    }
  }
  assert_eq(clip_push_count, 3)

  // Plane 0: must traverse through plane-1 overlay_leaf (inheriting its clip,
  // scroll, and 0.9 opacity layer WITHOUT emitting overlay_leaf's own box!) to draw nested_p0.
  let f0_deep = @display_list.build_display_list_for_plane(scene, 0, [vp])
  rp_assert_wire_roundtrip(f0_deep)
  let i0_deep = rp_interpret(f0_deep.ops())
  // outer + mid_rect + mid_path + nested_p0 = 4 draws (no overlay_leaf!).
  assert_eq(i0_deep.draws.length(), 4)
  let last_draw = i0_deep.draws[3]
  assert_eq(
    last_draw.paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(50, 150, 220)),
  )
  assert_true(
    rp_transform_approx_eq(
      last_draw.world_transform,
      scene.world_self_transform(nested_p0).unwrap(),
    ),
  )
  assert_eq(last_draw.active_clips.length(), 4)
  assert_eq(last_draw.active_layers.length(), 3)

  // Now add a plane-1 grandchild under nested_p0: plane 1 must bridge through nested_p0.
  let deep_p1 = scene.create_node(
    visual=rp_solid_box(255, 80, 160),
    rect=@math.Rect::new(2.0, 2.0, 12.0, 10.0),
    plane=Some(1),
  )
  assert_true(scene.append_child(nested_p0, deep_p1))
  ignore(scene.flush_frame_by_plane(viewport=vp))
  let f1_bridge = @display_list.build_display_list_for_plane(scene, 1, [vp])
  rp_assert_wire_roundtrip(f1_bridge)
  let i1_bridge = rp_interpret(f1_bridge.ops())
  assert_eq(i1_bridge.draws.length(), 2)
  assert_eq(
    i1_bridge.draws[1].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(255, 80, 160)),
  )
  assert_true(
    rp_transform_approx_eq(
      i1_bridge.draws[1].world_transform,
      scene.world_self_transform(deep_p1).unwrap(),
    ),
  )
  assert_eq(i1_bridge.draws[1].active_clips.length(), 4)
  assert_eq(i1_bridge.draws[1].active_layers.length(), 3)

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05 & R-03: empty target branches under stateful non-target ancestors roll back to zero ops" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Stateful plane-0 ancestor whose own box intersects the damage region [0..100, 0..100],
  // guaranteeing visit_node enters the ancestor and pushes transform/layer/clip/scroll.
  let ancestor = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(40, 40, 40)),
      opacity=0.6,
      blend_mode=@primitive.BlendMode::Multiply,
      clip=@primitive.ClipShape::rounded_rect(
        @math.RoundedRect::uniform(@math.Rect::new(0.0, 0.0, 500.0, 500.0), 8.0),
      ),
    ),
    rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0),
    local_transform=@math.Transform2D::translate(5.0, 5.0),
    scroll_offset=@math.Vec2::new(2.0, 2.0),
  )
  assert_true(scene.append_child(root, ancestor))

  // 1. Out-of-damage plane-1 child.
  let far_p1 = scene.create_node(
    visual=rp_solid_box(200, 0, 0),
    rect=@math.Rect::new(300.0, 300.0, 40.0, 40.0),
    plane=Some(1),
  )
  // 2. Invisible plane-1 child inside damage.
  let hidden_p1 = scene.create_node(
    visual=rp_solid_box(0, 200, 0),
    rect=@math.Rect::new(10.0, 10.0, 30.0, 30.0),
    visible=false,
    plane=Some(1),
  )
  // 3. Opacity-0 plane-1 child inside damage.
  let trans_p1 = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(0, 0, 200)),
      opacity=0.0,
    ),
    rect=@math.Rect::new(10.0, 10.0, 30.0, 30.0),
    plane=Some(1),
  )
  // 4. Inkless DismissScrim (fill=Paint::none()) plane-1 child inside damage.
  let inkless_p1 = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::new(fill=@primitive.Paint::none()),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
    plane=Some(1),
  )
  // 5. Ultra-thin rect that collapses to empty under pixel_snap_scale = 1.0.
  let thin_p1 = scene.create_node(
    visual=rp_solid_box(200, 200, 0),
    rect=@math.Rect::new(20.2, 20.2, 0.1, 0.1),
    plane=Some(1),
  )
  // 6. Singular transform container holding a plane-1 child.
  let singular_p0 = scene.create_node(
    rect=@math.Rect::new(10.0, 10.0, 50.0, 50.0),
    local_transform=@math.Transform2D::scale(0.0, 0.0),
  )
  let under_singular_p1 = scene.create_node(
    visual=rp_solid_box(255, 0, 255),
    rect=@math.Rect::new(0.0, 0.0, 20.0, 20.0),
    plane=Some(1),
  )
  // 7. Empty-clip container holding a plane-1 child.
  let empty_clip_p0 = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::empty()),
    ),
    rect=@math.Rect::new(10.0, 10.0, 50.0, 50.0),
  )
  let under_empty_clip_p1 = scene.create_node(
    visual=rp_solid_box(0, 255, 255),
    rect=@math.Rect::new(0.0, 0.0, 20.0, 20.0),
    plane=Some(1),
  )

  for n in [
    far_p1, hidden_p1, trans_p1, inkless_p1, thin_p1, singular_p0, empty_clip_p0,
  ] {
    assert_true(scene.append_child(ancestor, n))
  }
  assert_true(scene.append_child(singular_p0, under_singular_p1))
  assert_true(scene.append_child(empty_clip_p0, under_empty_clip_p1))
  ignore(scene.flush_frame_by_plane())

  // Damage covers ancestor's [0..120, 0..120] region (disjoint from far_p1 at 300..340).
  // With pixel_snap_scale = 1.0, thin_p1 also collapses to empty -> ZERO plane-1 draws.
  let local_dmg = [@math.Rect::new(0.0, 0.0, 120.0, 120.0)]
  let frame = @display_list.build_display_list_for_plane(
    scene,
    1,
    local_dmg,
    config=@display_list.DisplayListConfig::with_pixel_snap(1.0),
  )
  rp_assert_wire_roundtrip(frame)
  assert_true(frame.has_damage())
  assert_false(frame.has_ops())
  assert_false(frame.is_noop())
  assert_eq(frame.op_count(), 0)

  // Sanity check: plane 0 DOES emit ancestor's box on the same damage region.
  let frame0 = @display_list.build_display_list_for_plane(
    scene,
    0,
    local_dmg,
    config=@display_list.DisplayListConfig::with_pixel_snap(1.0),
  )
  rp_assert_wire_roundtrip(frame0)
  assert_true(frame0.has_ops())
  assert_eq(rp_interpret(frame0.ops()).draws.length(), 1)

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05: static frame is_noop O(1) and tombstone-only erase frame has_damage && !has_ops" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let base_node = scene.create_node(
    visual=rp_solid_box(30, 30, 30),
    rect=@math.Rect::new(0.0, 0.0, 400.0, 300.0),
  )
  let overlay_node = scene.create_node(
    visual=rp_solid_box(240, 120, 20),
    rect=@math.Rect::new(50.0, 60.0, 120.0, 80.0),
    plane=Some(1),
  )
  assert_true(scene.append_child(root, base_node))
  assert_true(scene.append_child(root, overlay_node))
  ignore(scene.flush_frame_by_plane())

  // Empty damage & empty-only damage -> O(1) DisplayFrame::empty() + BuildStats::zero().
  let snap_cfg = @display_list.DisplayListConfig::with_pixel_snap(2.0)
  let (noop1, stats1) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    1,
    [],
    config=snap_cfg,
  )
  assert_eq(noop1, @display_list.DisplayFrame::empty())
  assert_true(noop1.is_noop())
  assert_false(noop1.has_damage())
  assert_false(noop1.has_ops())
  assert_false(noop1.is_pixel_snapped())
  assert_eq(stats1, @display_list.BuildStats::zero())

  let (noop2, stats2) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    1,
    [
      @math.Rect::empty(),
      @math.Rect::new(10.0, 10.0, 0.0, 25.0),
      @math.Rect::new(0.0, 0.0, -4.0, 10.0),
    ],
    config=snap_cfg,
  )
  assert_eq(noop2, @display_list.DisplayFrame::empty())
  assert_true(noop2.is_noop())
  assert_eq(stats2, @display_list.BuildStats::zero())

  // Removing the last plane-1 node yields tombstone-only damage on plane 1.
  assert_true(scene.remove_node(overlay_node))
  let by_plane = scene.flush_frame_by_plane()
  assert_eq(by_plane.get(0), None)
  let dmg1 = by_plane.get(1).unwrap_or([])
  assert_true(dmg1.length() > 0)

  let (erase_frame, erase_stats) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    1,
    dmg1,
    config=snap_cfg,
  )
  rp_assert_wire_roundtrip(erase_frame)
  assert_true(erase_frame.has_damage())
  assert_false(erase_frame.has_ops())
  assert_false(erase_frame.is_noop())
  assert_true(erase_frame.is_empty())
  assert_true(erase_frame.is_pixel_snapped())
  // Pruned immediately at root in O(1) despite live overlapping base_node.
  assert_eq(erase_stats.visited_nodes(), 0)
  assert_eq(erase_stats.culled_subtrees(), 1)

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05 & D-02: unflushed dirty-plane mutations emit accurately with zero false pruning" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let vp = @math.Rect::new(0.0, 0.0, 800.0, 600.0)

  let base_group = scene.create_node(
    rect=@math.Rect::new(0.0, 0.0, 400.0, 400.0),
  )
  assert_true(scene.append_child(root, base_group))
  for i = 0; i < 200; i = i + 1 {
    let b = scene.create_node(
      visual=rp_solid_box(50, 50, 50),
      rect=@math.Rect::new(
        (i % 20).to_double() * 15.0,
        (i / 20).to_double() * 15.0,
        12.0,
        12.0,
      ),
    )
    assert_true(scene.append_child(base_group, b))
  }

  let branch_parent = scene.create_node(
    visual=rp_solid_box(200, 80, 40),
    rect=@math.Rect::new(500.0, 20.0, 100.0, 100.0),
  )
  let branch_child = scene.create_node(
    visual=rp_solid_box(40, 200, 80),
    rect=@math.Rect::new(10.0, 10.0, 40.0, 40.0),
  )
  assert_true(scene.append_child(root, branch_parent))
  assert_true(scene.append_child(branch_parent, branch_child))
  ignore(scene.flush_frame_by_plane(viewport=vp))

  // Mutate branch_parent to plane 1 WITHOUT calling flush_frame!
  assert_true(scene.set_plane(branch_parent, Some(1)))
  assert_true(scene.has_dirty_plane(branch_parent))
  assert_false(scene.has_dirty_plane(branch_child))

  // Plane 1 must emit BOTH branch_parent and inheriting branch_child while
  // still pruning the clean 200-node base_group in O(1).
  let (dirty_f1, dirty_s1) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    1,
    [vp],
  )
  rp_assert_wire_roundtrip(dirty_f1)
  let dirty_i1 = rp_interpret(dirty_f1.ops())
  assert_eq(dirty_i1.draws.length(), 2)
  assert_eq(
    dirty_i1.draws[0].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(200, 80, 40)),
  )
  assert_eq(
    dirty_i1.draws[1].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(40, 200, 80)),
  )
  assert_true(dirty_s1.visited_nodes() <= 4)
  assert_true(dirty_s1.culled_subtrees() >= 1)

  // Plane 0 in the same unflushed state must NOT emit branch_parent or branch_child.
  let dirty_f0 = @display_list.build_display_list_for_plane(scene, 0, [vp])
  rp_assert_wire_roundtrip(dirty_f0)
  assert_eq(rp_interpret(dirty_f0.ops()).draws.length(), 200)

  // Flush, then mutate root itself to plane 2 WITHOUT flushing:
  // base_group (inheriting) must emit on plane 2, while explicit branch_parent stays on plane 1.
  ignore(scene.flush_frame_by_plane(viewport=vp))
  assert_true(scene.set_plane(root, Some(2)))
  let dirty_root_p2 = @display_list.build_display_list_for_plane(scene, 2, [vp])
  rp_assert_wire_roundtrip(dirty_root_p2)
  assert_eq(rp_interpret(dirty_root_p2.ops()).draws.length(), 200)
  let dirty_root_p0 = @display_list.build_display_list_for_plane(scene, 0, [vp])
  rp_assert_wire_roundtrip(dirty_root_p0)
  assert_eq(dirty_root_p0.op_count(), 0)
  let dirty_root_p1 = @display_list.build_display_list_for_plane(scene, 1, [vp])
  rp_assert_wire_roundtrip(dirty_root_p1)
  assert_eq(rp_interpret(dirty_root_p1.ops()).draws.length(), 2)

  // Revert root to None, flush, then test unflushed reparent into a plane-1 container.
  assert_true(scene.set_plane(root, None))
  ignore(scene.flush_frame_by_plane(viewport=vp))
  let movable_parent = scene.create_node(
    visual=rp_solid_box(90, 90, 240),
    rect=@math.Rect::new(20.0, 20.0, 30.0, 30.0),
  )
  let movable_leaf = scene.create_node(
    visual=rp_solid_box(240, 90, 240),
    rect=@math.Rect::new(5.0, 5.0, 15.0, 15.0),
  )
  assert_true(scene.append_child(root, movable_parent))
  assert_true(scene.append_child(movable_parent, movable_leaf))
  ignore(scene.flush_frame_by_plane(viewport=vp))

  // Reparent movable_parent under branch_parent (plane 1) without flushing.
  assert_true(scene.reparent(movable_parent, branch_parent))
  let (reparent_f1, reparent_s1) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    1,
    [vp],
  )
  rp_assert_wire_roundtrip(reparent_f1)
  // branch_parent + branch_child + movable_parent + movable_leaf = 4 draws!
  assert_eq(rp_interpret(reparent_f1.ops()).draws.length(), 4)
  assert_true(reparent_s1.visited_nodes() <= 6)

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05 & R-03 & C-02: 10,000 base nodes + 5 overlay nodes O(K) visited_nodes pruning and zero-leak cleanup" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let vp = @math.Rect::new(0.0, 0.0, 1200.0, 800.0)

  let base_layer = scene.create_node(
    rect=@math.Rect::new(0.0, 0.0, 1200.0, 800.0),
  )
  assert_true(scene.append_child(root, base_layer))
  let base_nodes : Array[@math.SceneNodeId] = []
  for i = 0; i < 10000; i = i + 1 {
    let x = (i % 100).to_double() * 12.0
    let y = (i / 100).to_double() * 8.0
    let node = scene.create_node(
      visual=rp_solid_box(28, 32, 42),
      rect=@math.Rect::new(x, y, 10.0, 6.0),
    )
    assert_true(scene.append_child(base_layer, node))
    base_nodes.push(node)
  }

  let overlay_layer = scene.create_node(
    rect=@math.Rect::new(0.0, 0.0, 1200.0, 800.0),
    plane=Some(1),
  )
  assert_true(scene.append_child(root, overlay_layer))
  let overlays : Array[@math.SceneNodeId] = []
  for i = 0; i < 5; i = i + 1 {
    let ov = scene.create_node(
      visual=rp_solid_box(240, 180, 40),
      rect=@math.Rect::new(100.0 + i.to_double() * 120.0, 100.0, 80.0, 50.0),
    )
    assert_true(scene.append_child(overlay_layer, ov))
    overlays.push(ov)
  }

  ignore(scene.flush_frame_by_plane(viewport=vp))

  // 1. Even under full-viewport damage overlapping all 10,000 base nodes,
  // building plane 1 visits only O(K) nodes (root + overlay_layer + 5 overlays = 7 <= 16).
  let (full_ov, full_ov_stats) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    1,
    [vp],
  )
  rp_assert_wire_roundtrip(full_ov)
  assert_eq(rp_interpret(full_ov.ops()).draws.length(), 5)
  assert_eq(full_ov_stats.visited_nodes(), 7)
  assert_true(full_ov_stats.visited_nodes() <= 16)
  assert_eq(full_ov_stats.culled_subtrees(), 1)

  // 2. Base-only update leaves plane 1 strictly empty -> O(1) is_noop.
  assert_true(
    scene.set_rect(base_nodes[5000], @math.Rect::new(50.0, 50.0, 14.0, 8.0)),
  )
  let base_mut_dmg = scene.flush_frame_by_plane(viewport=vp)
  assert_true(base_mut_dmg.get(0) is Some(_))
  assert_eq(base_mut_dmg.get(1), None)
  let (noop_ov, noop_stats) = @display_list.build_display_list_with_stats_for_plane(
    scene,
    1,
    base_mut_dmg.get(1).unwrap_or([]),
  )
  assert_true(noop_ov.is_noop())
  assert_eq(noop_stats, @display_list.BuildStats::zero())

  // 3. Overlay-only update overlapping base grid -> plane 0 empty, plane 1 O(K) build.
  assert_true(
    scene.set_rect(overlays[2], @math.Rect::new(360.0, 140.0, 80.0, 50.0)),
  )
  let ov_mut_dmg = scene.flush_frame_by_plane(viewport=vp)
  assert_eq(ov_mut_dmg.get(0), None)
  let dmg1 = ov_mut_dmg.get(1).unwrap_or([])
  assert_true(dmg1.length() > 0)
  let (inc_ov, inc_stats) = @display_list.build_display_list_with_stats_for_plane(
    scene, 1, dmg1,
  )
  rp_assert_wire_roundtrip(inc_ov)
  assert_true(inc_ov.has_ops())
  assert_true(inc_stats.visited_nodes() <= 16)
  assert_true(inc_stats.culled_subtrees() >= 1)

  // 4. Removing overlay_layer emits tombstone-only erase frame on plane 1 in O(1).
  assert_true(scene.remove_node(overlay_layer))
  let clear_dmg = scene.flush_frame_by_plane(viewport=vp)
  assert_eq(clear_dmg.get(0), None)
  let dmg1_clear = clear_dmg.get(1).unwrap_or([])
  assert_true(dmg1_clear.length() > 0)
  let (erase_ov, erase_stats) = @display_list.build_display_list_with_stats_for_plane(
    scene, 1, dmg1_clear,
  )
  rp_assert_wire_roundtrip(erase_ov)
  assert_true(erase_ov.has_damage())
  assert_false(erase_ov.has_ops())
  assert_false(erase_ov.is_noop())
  assert_eq(erase_stats.visited_nodes(), 0)
  assert_eq(erase_stats.culled_subtrees(), 1)

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
