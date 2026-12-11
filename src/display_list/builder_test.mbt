///|
fn approx_eq(a : Double, b : Double, eps? : Double = 1.0e-9) -> Bool {
  (a - b).abs() <= eps
}

///|
fn red_box() -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(@math.Color::from_rgb8(220, 40, 40)),
  )
}

///|
fn color_box(r : Int32, g : Int32, b : Int32) -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(@math.Color::from_rgb8(r, g, b)),
  )
}

///|
/// Reference 2D state-stack interpreter used by tests to verify accumulated
/// world transforms, world-space primitive rects, clip nesting, and strict
/// stack discipline against `SceneGraph` ground truth.
priv struct DrawnRectEvent {
  world_rect : @math.Rect
  world_transform : @math.Transform2D
  clip_depth : Int32
  layer_depth : Int32
  paint : @primitive.Paint
}

///|
priv struct InterpretedFrame {
  drawn_rects : Array[DrawnRectEvent]
  world_clips : Array[@math.Rect]
  total_draws : Int32
}

///|
fn interpret_ops(ops : Array[@display_list.RenderOp]) -> InterpretedFrame {
  let transform_stack : Array[@math.Transform2D] = [
    @math.Transform2D::identity(),
  ]
  let mut clip_depth : Int32 = 0
  let mut layer_depth : Int32 = 0
  let drawn_rects : Array[DrawnRectEvent] = []
  let world_clips : Array[@math.Rect] = []
  let mut total_draws : Int32 = 0

  for i = 0; i < ops.length(); i = i + 1 {
    let cur = transform_stack[transform_stack.length() - 1]
    match ops[i] {
      @display_list.RenderOp::PushTransform(t) =>
        transform_stack.push(cur.mul(t))
      @display_list.RenderOp::PopTransform => ignore(transform_stack.pop())
      @display_list.RenderOp::PushClipRect(r) => {
        clip_depth = clip_depth + 1
        world_clips.push(cur.transform_rect_aabb(r))
      }
      @display_list.RenderOp::PushClipRoundedRect(rr) => {
        clip_depth = clip_depth + 1
        world_clips.push(cur.transform_rect_aabb(rr.rect()))
      }
      @display_list.RenderOp::PushClipPath(path) => {
        clip_depth = clip_depth + 1
        world_clips.push(cur.transform_rect_aabb(path.bounds()))
      }
      @display_list.RenderOp::PopClip => clip_depth = clip_depth - 1
      @display_list.RenderOp::PushOpacityLayer(..) =>
        layer_depth = layer_depth + 1
      @display_list.RenderOp::PopOpacityLayer => layer_depth = layer_depth - 1
      @display_list.RenderOp::DrawRectFill(r, paint) => {
        total_draws = total_draws + 1
        drawn_rects.push({
          world_rect: cur.transform_rect_aabb(r),
          world_transform: cur,
          clip_depth,
          layer_depth,
          paint,
        })
      }
      @display_list.RenderOp::DrawRoundedRectFill(rr, paint) => {
        total_draws = total_draws + 1
        drawn_rects.push({
          world_rect: cur.transform_rect_aabb(rr.rect()),
          world_transform: cur,
          clip_depth,
          layer_depth,
          paint,
        })
      }
      @display_list.RenderOp::DrawRectStroke(_, _)
      | @display_list.RenderOp::DrawRoundedRectStroke(_, _)
      | @display_list.RenderOp::DrawBoxShadow(_, _)
      | @display_list.RenderOp::DrawPathFill(_, _)
      | @display_list.RenderOp::DrawPathStroke(_, _)
      | @display_list.RenderOp::DrawTextRun(..)
      | @display_list.RenderOp::DrawImage(..) => total_draws = total_draws + 1
    }
  }
  { drawn_rects, world_clips, total_draws }
}

///|
test "static frame O(1) zero-overhead and empty damage filtering" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let n = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(10.0, 20.0, 100.0, 80.0),
  )
  assert_true(scene.append_child(scene.root(), n))
  let initial_damage = scene.flush_frame()
  assert_true(initial_damage.length() > 0)

  // Second flush with no mutations yields empty damage (static frame).
  let static_damage = scene.flush_frame()
  assert_eq(static_damage.length(), 0)

  let (frame0, stats0) = @display_list.build_display_list_with_stats(
    scene,
    static_damage,
    config=@display_list.DisplayListConfig::with_pixel_snap(2.0),
  )
  assert_eq(frame0, @display_list.DisplayFrame::empty())
  assert_eq(frame0.op_count(), 0)
  assert_eq(frame0.damage_rect_count(), 0)
  assert_true(frame0.is_empty())
  assert_true(!frame0.is_pixel_snapped())
  assert_true(frame0.is_stack_balanced())
  assert_eq(stats0.visited_nodes(), 0)
  assert_eq(stats0.culled_subtrees(), 0)

  // Damage array containing only empty / degenerate rectangles is also static.
  let empty_only = [
    @math.Rect::empty(),
    @math.Rect::new(0.0, 0.0, 0.0, 50.0),
    @math.Rect::new(0.0, 0.0, -10.0, 20.0),
  ]
  let (frame1, stats1) = @display_list.build_display_list_with_stats(
    scene, empty_only,
  )
  assert_eq(frame1, @display_list.DisplayFrame::empty())
  assert_eq(stats1, @display_list.BuildStats::zero())

  // Mixed valid + empty damage filters out empty rects.
  let valid_r = @math.Rect::new(10.0, 20.0, 50.0, 50.0)
  let frame2 = @display_list.build_display_list(scene, [
    @math.Rect::empty(),
    valid_r,
    @math.Rect::new(5.0, 5.0, 0.0, 0.0),
  ])
  assert_eq(frame2.damage_rects(), [valid_r])
  assert_eq(frame2.damage_rect_at(0), Some(valid_r))
  assert_eq(frame2.damage_rect_at(1), None)
  assert_eq(frame2.damage_rect_at(-1), None)
  assert_true(frame2.op_count() > 0)
  assert_true(frame2.is_stack_balanced())

  // `DisplayFrame::from_parts` filters empty rects and copies defensively.
  let input_rects = [@math.Rect::empty(), valid_r]
  let input_ops = [
    @display_list.RenderOp::draw_rect_fill(
      @math.Rect::new(0.0, 0.0, 10.0, 10.0),
      @primitive.Paint::solid(@math.Color::white()),
    ),
  ]
  let constructed = @display_list.DisplayFrame::from_parts(
    input_rects,
    input_ops,
    pixel_snapped=true,
  )
  input_rects.clear()
  input_ops.clear()
  assert_eq(constructed.damage_rects(), [valid_r])
  assert_eq(constructed.op_count(), 1)
  assert_true(constructed.is_pixel_snapped())
  let returned_ops = constructed.ops()
  returned_ops.clear()
  assert_eq(constructed.op_count(), 1)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "RenderOp smart constructors sanitize NaN/Inf/-0.0 and LIFO stack validator catches all errors" {
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0
  let rect = @math.Rect::new(0.0, 0.0, 50.0, 20.0)
  let rrect = @math.RoundedRect::uniform(rect, 4.0)
  let paint = @primitive.Paint::solid(@math.Color::from_rgb8(10, 20, 30))
  let stroke = @primitive.StrokeStyle::solid(2.0, @math.Color::black())
  let shadow = @primitive.BoxShadow::new(
    @math.Vec2::new(2.0, 4.0),
    6.0,
    1.0,
    @math.Color::from_rgba8(0, 0, 0, 100),
  )
  let path = @primitive.VectorPath::from_rect(rect)
  let text_style = @primitive.TextRunVisual::new(@math.Color::black())

  // Opacity clamping & NaN/-0.0 elimination.
  let op_nan = @display_list.RenderOp::push_opacity_layer(nan, rect)
  let op_ninf = @display_list.RenderOp::push_opacity_layer(neg_inf, rect)
  let op_nzero = @display_list.RenderOp::push_opacity_layer(neg_zero, rect)
  let op_zero = @display_list.RenderOp::push_opacity_layer(0.0, rect)
  let op_pinf = @display_list.RenderOp::push_opacity_layer(pos_inf, rect)
  let op_over = @display_list.RenderOp::push_opacity_layer(3.5, rect)
  let op_one = @display_list.RenderOp::push_opacity_layer(1.0, rect)
  assert_eq(op_nan, op_zero)
  assert_eq(op_ninf, op_zero)
  assert_eq(op_nzero, op_zero)
  assert_eq(op_pinf, op_one)
  assert_eq(op_over, op_one)
  match op_nzero {
    @display_list.RenderOp::PushOpacityLayer(opacity~, ..) =>
      assert_eq(opacity.reinterpret_as_uint64(), 0.0.reinterpret_as_uint64())
    _ => fail("expected PushOpacityLayer")
  }

  // Baseline sanitization on DrawTextRun.
  let tid = @primitive.ShapedTextId::from_raw(7)
  let t_nan = @display_list.RenderOp::draw_text_run(
    tid,
    rect,
    text_style,
    baseline=Some(nan),
  )
  let t_pinf = @display_list.RenderOp::draw_text_run(
    tid,
    rect,
    text_style,
    baseline=Some(pos_inf),
  )
  let t_ninf = @display_list.RenderOp::draw_text_run(
    tid,
    rect,
    text_style,
    baseline=Some(neg_inf),
  )
  let t_none = @display_list.RenderOp::draw_text_run(tid, rect, text_style)
  assert_eq(t_nan, t_none)
  assert_eq(t_pinf, t_none)
  assert_eq(t_ninf, t_none)
  let t_nzero = @display_list.RenderOp::draw_text_run(
    tid,
    rect,
    text_style,
    baseline=Some(neg_zero),
  )
  match t_nzero {
    @display_list.RenderOp::DrawTextRun(baseline=Some(b), ..) =>
      assert_eq(b.reinterpret_as_uint64(), 0.0.reinterpret_as_uint64())
    _ => fail("expected Some(0.0) baseline")
  }

  // DisplayListConfig sanitization.
  assert_eq(
    @display_list.DisplayListConfig::with_pixel_snap(nan).pixel_snap_scale(),
    None,
  )
  assert_eq(
    @display_list.DisplayListConfig::with_pixel_snap(pos_inf).pixel_snap_scale(),
    None,
  )
  assert_eq(
    @display_list.DisplayListConfig::with_pixel_snap(0.0).pixel_snap_scale(),
    None,
  )
  assert_eq(
    @display_list.DisplayListConfig::with_pixel_snap(-2.0).pixel_snap_scale(),
    None,
  )
  assert_eq(
    @display_list.DisplayListConfig::with_pixel_snap(2.0).pixel_snap_scale(),
    Some(2.0),
  )

  // All 17 RenderOp variants balanced & directly pattern-matched outside pkg.
  let all_ops : Array[@display_list.RenderOp] = [
    @display_list.RenderOp::push_transform(@math.Transform2D::translate(1.0, 2.0)),
    @display_list.RenderOp::push_opacity_layer(
      0.75,
      rect,
      blend_mode=@primitive.BlendMode::Multiply,
    ),
    @display_list.RenderOp::push_clip_rect(rect),
    @display_list.RenderOp::push_clip_rounded_rect(rrect),
    @display_list.RenderOp::push_clip_path(path),
    @display_list.RenderOp::draw_rect_fill(rect, paint),
    @display_list.RenderOp::draw_rect_stroke(rect, stroke),
    @display_list.RenderOp::draw_rounded_rect_fill(rrect, paint),
    @display_list.RenderOp::draw_rounded_rect_stroke(rrect, stroke),
    @display_list.RenderOp::draw_box_shadow(rrect, shadow),
    @display_list.RenderOp::draw_path_fill(path, paint),
    @display_list.RenderOp::draw_path_stroke(path, stroke),
    @display_list.RenderOp::draw_text_run(
      tid,
      rect,
      text_style,
      baseline=Some(14.5),
    ),
    @display_list.RenderOp::draw_image(
      @primitive.ImageId::from_raw(3),
      rect,
      source_rect=Some(@math.Rect::new(0.0, 0.0, 16.0, 16.0)),
      fit=@primitive.ImageFit::Cover,
      radii=@math.CornerRadii::uniform(6.0),
    ),
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_transform(),
  ]
  assert_eq(@display_list.validate_stack_balance(all_ops), Ok(()))

  // Underflow errors.
  assert_eq(
    @display_list.validate_stack_balance([
      @display_list.RenderOp::pop_transform(),
    ]),
    Err(
      @display_list.StackBalanceError::Underflow(
        op_index=0,
        found=@display_list.StackKind::Transform,
      ),
    ),
  )
  assert_eq(
    @display_list.validate_stack_balance([@display_list.RenderOp::pop_clip()]),
    Err(
      @display_list.StackBalanceError::Underflow(
        op_index=0,
        found=@display_list.StackKind::Clip,
      ),
    ),
  )
  assert_eq(
    @display_list.validate_stack_balance([
      @display_list.RenderOp::pop_opacity_layer(),
    ]),
    Err(
      @display_list.StackBalanceError::Underflow(
        op_index=0,
        found=@display_list.StackKind::OpacityLayer,
      ),
    ),
  )

  // Cross-nested mismatch error.
  let cross_nested = [
    @display_list.RenderOp::push_transform(@math.Transform2D::identity()),
    @display_list.RenderOp::push_clip_rect(rect),
    @display_list.RenderOp::pop_transform(),
    @display_list.RenderOp::pop_clip(),
  ]
  assert_eq(
    @display_list.validate_stack_balance(cross_nested),
    Err(
      @display_list.StackBalanceError::MismatchedPop(
        op_index=2,
        expected=@display_list.StackKind::Clip,
        found=@display_list.StackKind::Transform,
      ),
    ),
  )
  let bad_frame = @display_list.DisplayFrame::from_parts([rect], cross_nested)
  assert_true(!bad_frame.is_stack_balanced())

  // Unclosed stack frames.
  let unclosed = [
    @display_list.RenderOp::push_transform(@math.Transform2D::identity()),
    @display_list.RenderOp::push_opacity_layer(0.5, rect),
  ]
  assert_eq(
    @display_list.validate_stack_balance(unclosed),
    Err(
      @display_list.StackBalanceError::Unclosed(remaining=[
        @display_list.StackKind::Transform,
        @display_list.StackKind::OpacityLayer,
      ]),
    ),
  )
}

///|
test "unified root gating: root invisible, root opacity=0, outside damage, and deletion tombstone" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let child = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(10.0, 10.0, 80.0, 60.0),
  )
  assert_true(scene.append_child(root, child))
  let dmg = scene.flush_frame()
  assert_true(dmg.length() > 0)

  // 1. Damage completely outside entire scene subtree -> O(1) prune at root.
  let outside = [@math.Rect::new(500.0, 500.0, 40.0, 40.0)]
  let (f_out, s_out) = @display_list.build_display_list_with_stats(
    scene, outside,
  )
  assert_eq(f_out.damage_rects(), outside)
  assert_eq(f_out.op_count(), 0)
  assert_eq(s_out.visited_nodes(), 0)
  assert_eq(s_out.culled_subtrees(), 1)
  assert_true(f_out.is_stack_balanced())

  // 2. Root opacity = 0.0 -> O(1) prune at root, zero ops emitted.
  assert_true(
    scene.set_visual(root, @primitive.NodeVisual::container(opacity=0.0)),
  )
  ignore(scene.flush_frame())
  let (f_trans, s_trans) = @display_list.build_display_list_with_stats(
    scene, dmg,
  )
  assert_eq(f_trans.damage_rects(), dmg)
  assert_eq(f_trans.op_count(), 0)
  assert_eq(s_trans.visited_nodes(), 0)
  assert_eq(s_trans.culled_subtrees(), 1)

  // Restore root opacity and test root visible = false.
  assert_true(
    scene.set_visual(root, @primitive.NodeVisual::container(opacity=1.0)),
  )
  assert_true(scene.set_visible(root, false))
  ignore(scene.flush_frame())
  let (f_hid, s_hid) = @display_list.build_display_list_with_stats(scene, dmg)
  assert_eq(f_hid.damage_rects(), dmg)
  assert_eq(f_hid.op_count(), 0)
  assert_eq(s_hid.visited_nodes(), 0)
  assert_eq(s_hid.culled_subtrees(), 1)

  // Restore root visible and delete child -> deletion tombstone damage frame.
  assert_true(scene.set_visible(root, true))
  ignore(scene.flush_frame())
  assert_true(scene.remove_node(child))
  let tombstone_dmg = scene.flush_frame()
  assert_true(tombstone_dmg.length() > 0)
  let (f_tomb, s_tomb) = @display_list.build_display_list_with_stats(
    scene, tombstone_dmg,
  )
  assert_eq(f_tomb.damage_rects(), tombstone_dmg)
  assert_eq(f_tomb.op_count(), 0)
  assert_eq(s_tomb.visited_nodes(), 0)
  assert_eq(s_tomb.culled_subtrees(), 1)
  assert_true(f_tomb.is_stack_balanced())

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "1,125-node hierarchical scene localized single-point and two-corner damage culling" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(
    rt,
    damage_config=@spatial.DamageConfig::default().with_max_rects(4),
  )
  let root = scene.root()

  // 25 columns x 45 rows = 1,125 leaf boxes across a 3750x2700 canvas.
  let cols : Int32 = 25
  let rows : Int32 = 45
  let mut target_leaf = @math.SceneNodeId::none()
  let mut corner_leaf = @math.SceneNodeId::none()

  for c = 0; c < cols; c = c + 1 {
    let col = scene.create_node(
      rect=@math.Rect::new(c.to_double() * 150.0, 0.0, 140.0, 2700.0),
    )
    assert_true(scene.append_child(root, col))
    for r = 0; r < rows; r = r + 1 {
      let leaf = scene.create_node(
        visual=color_box((c * 10) % 255, (r * 5) % 255, 180),
        rect=@math.Rect::new(0.0, r.to_double() * 60.0, 120.0, 50.0),
      )
      assert_true(scene.append_child(col, leaf))
      if c == 12 && r == 22 {
        target_leaf = leaf
      }
      if c == 24 && r == 44 {
        corner_leaf = leaf
      }
    }
  }
  ignore(scene.flush_frame())

  // Single localized mutation on 1 leaf out of 1,125.
  assert_true(scene.set_visual(target_leaf, color_box(255, 0, 128)))
  let single_dmg = scene.flush_frame()
  assert_eq(single_dmg.length(), 1)

  let (frame_one, stats_one) = @display_list.build_display_list_with_stats(
    scene, single_dmg,
  )
  assert_true(frame_one.is_stack_balanced())
  // Only root + 1 column + 1 target leaf should be visited (3 << 20 << 1,151).
  assert_eq(stats_one.visited_nodes(), 3)
  assert_true(stats_one.visited_nodes() < 20)
  assert_true(stats_one.culled_subtrees() > 60)
  let interp1 = interpret_ops(frame_one.ops())
  assert_eq(interp1.drawn_rects.length(), 1)
  assert_eq(
    interp1.drawn_rects[0].world_rect,
    @math.Rect::new(12.0 * 150.0, 22.0 * 60.0, 120.0, 50.0),
  )

  // Two distant corners updated simultaneously (bounded multi-rect damage).
  assert_true(scene.set_visual(target_leaf, color_box(10, 250, 10)))
  assert_true(scene.set_visual(corner_leaf, color_box(250, 250, 10)))
  let dual_dmg = scene.flush_frame()
  assert_eq(dual_dmg.length(), 2)
  let (frame_two, stats_two) = @display_list.build_display_list_with_stats(
    scene, dual_dmg,
  )
  assert_true(frame_two.is_stack_balanced())
  // Root + 2 columns + 2 leaves = 5 nodes visited out of 1,151.
  assert_eq(stats_two.visited_nodes(), 5)
  let interp2 = interpret_ops(frame_two.ops())
  assert_eq(interp2.drawn_rects.length(), 2)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "forward paint order: z_index ascending with stable child insertion order" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let specs : Array[(Int32, Int32)] = [
    (10, 1),
    (-5, 2),
    (0, 3),
    (-5, 4),
    (10, 5),
    (0, 6),
  ]
  for i = 0; i < specs.length(); i = i + 1 {
    let (z, tag) = specs[i]
    let node = scene.create_node(
      visual=color_box(tag * 30, 50, 100),
      rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
      z_index=z,
    )
    assert_true(scene.append_child(root, node))
  }
  let dmg = scene.flush_frame()
  let frame = @display_list.build_display_list(scene, dmg)
  assert_true(frame.is_stack_balanced())
  let interp = interpret_ops(frame.ops())
  assert_eq(interp.drawn_rects.length(), 6)

  // Expected order of red channel tag*30: tags [2, 4, 3, 6, 1, 5]
  let expected_tags : Array[Int32] = [2, 4, 3, 6, 1, 5]
  for i = 0; i < expected_tags.length(); i = i + 1 {
    let expected_paint = @primitive.Paint::solid(
      @math.Color::from_rgb8(expected_tags[i] * 30, 50, 100),
    )
    assert_eq(interp.drawn_rects[i].paint, expected_paint)
  }

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "dual-matrix scroll separation, painter order (outer shadow -> fill -> inset -> stroke) before self clip" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let outer_shadow = @primitive.BoxShadow::new(
    @math.Vec2::new(6.0, 8.0),
    4.0,
    2.0,
    @math.Color::from_rgba8(0, 0, 0, 120),
    inset=false,
  )
  let inset_shadow = @primitive.BoxShadow::new(
    @math.Vec2::new(0.0, 2.0),
    3.0,
    0.0,
    @math.Color::from_rgba8(255, 255, 255, 80),
    inset=true,
  )
  let invisible_shadow = @primitive.BoxShadow::new(
    @math.Vec2::new(1.0, 1.0),
    2.0,
    0.0,
    @math.Color::transparent(),
  )
  let radii = @math.CornerRadii::uniform(12.0)
  let stroke = @primitive.StrokeStyle::solid(
    2.0,
    @math.Color::from_rgb8(30, 30, 30),
  )
  let clip_rrect = @math.RoundedRect::new(
    @math.Rect::new(0.0, 0.0, 200.0, 150.0),
    radii,
  )
  let scroller_vis = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(
      @math.Color::from_rgb8(240, 240, 245),
      radii~,
      stroke=Some(stroke),
      shadows=[inset_shadow, outer_shadow, invisible_shadow],
    ),
    clip=@primitive.ClipShape::rounded_rect(clip_rrect),
  )
  let scroller = scene.create_node(
    visual=scroller_vis,
    rect=@math.Rect::new(100.0, 50.0, 200.0, 150.0),
    scroll_offset=@math.Vec2::new(15.0, 40.0),
  )
  let child = scene.create_node(
    visual=color_box(40, 120, 220),
    rect=@math.Rect::new(20.0, 60.0, 50.0, 30.0),
  )
  assert_true(scene.append_child(root, scroller))
  assert_true(scene.append_child(scroller, child))

  let dmg = scene.flush_frame()
  let frame = @display_list.build_display_list(scene, dmg)
  assert_true(frame.is_stack_balanced())

  let ops = frame.ops()
  // Expected exact state-stack & painter ordering:
  // 0: PushTransform(T(100, 50))
  // 1: DrawBoxShadow(outer)       -- BEFORE self clip and scroll
  // 2: DrawRoundedRectFill        -- BEFORE self clip and scroll
  // 3: DrawBoxShadow(inset)       -- BEFORE self clip and scroll
  // 4: DrawRoundedRectStroke      -- BEFORE self clip and scroll
  // 5: PushClipRoundedRect        -- in W_self, BEFORE scroll
  // 6: PushTransform(T(-15, -40)) -- scroll applies ONLY to children
  // 7: PushTransform(T(20, 60))   -- child layout
  // 8: DrawRectFill               -- child
  // 9: PopTransform (child)
  // 10: PopTransform (scroll)
  // 11: PopClip
  // 12: PopTransform (scroller)
  assert_eq(ops.length(), 13)
  assert_eq(
    ops[0],
    @display_list.RenderOp::push_transform(
      @math.Transform2D::translate(100.0, 50.0),
    ),
  )
  assert_eq(
    ops[1],
    @display_list.RenderOp::draw_box_shadow(clip_rrect, outer_shadow),
  )
  assert_eq(
    ops[2],
    @display_list.RenderOp::draw_rounded_rect_fill(
      clip_rrect,
      @primitive.Paint::solid(@math.Color::from_rgb8(240, 240, 245)),
    ),
  )
  assert_eq(
    ops[3],
    @display_list.RenderOp::draw_box_shadow(clip_rrect, inset_shadow),
  )
  assert_eq(
    ops[4],
    @display_list.RenderOp::draw_rounded_rect_stroke(clip_rrect, stroke),
  )
  assert_eq(ops[5], @display_list.RenderOp::push_clip_rounded_rect(clip_rrect))
  assert_eq(
    ops[6],
    @display_list.RenderOp::push_transform(
      @math.Transform2D::translate(-15.0, -40.0),
    ),
  )
  assert_eq(
    ops[7],
    @display_list.RenderOp::push_transform(
      @math.Transform2D::translate(20.0, 60.0),
    ),
  )
  assert_eq(
    ops[8],
    @display_list.RenderOp::draw_rect_fill(
      @math.Rect::new(0.0, 0.0, 50.0, 30.0),
      @primitive.Paint::solid(@math.Color::from_rgb8(40, 120, 220)),
    ),
  )
  assert_eq(ops[9], @display_list.RenderOp::pop_transform())
  assert_eq(ops[10], @display_list.RenderOp::pop_transform())
  assert_eq(ops[11], @display_list.RenderOp::pop_clip())
  assert_eq(ops[12], @display_list.RenderOp::pop_transform())

  // Verify via interpreter: scroller at (100,50) clip_depth=0, child at (105,70) clip_depth=1.
  let interp = interpret_ops(ops)
  assert_eq(interp.total_draws, 5)
  assert_eq(interp.drawn_rects.length(), 2)
  assert_eq(
    interp.drawn_rects[0].world_rect,
    @math.Rect::new(100.0, 50.0, 200.0, 150.0),
  )
  assert_eq(
    Some(interp.drawn_rects[0].world_transform),
    scene.world_self_transform(scroller),
  )
  assert_eq(interp.drawn_rects[0].clip_depth, 0)
  assert_eq(interp.drawn_rects[0].layer_depth, 0)
  assert_eq(
    interp.drawn_rects[1].world_rect,
    @math.Rect::new(105.0, 70.0, 50.0, 30.0),
  )
  assert_eq(
    Some(interp.drawn_rects[1].world_transform),
    scene.world_self_transform(child),
  )
  assert_eq(interp.drawn_rects[1].clip_depth, 1)
  assert_eq(interp.drawn_rects[1].layer_depth, 0)
  assert_eq(interp.world_clips, [@math.Rect::new(100.0, 50.0, 200.0, 150.0)])

  // Damage hitting ONLY outer drop shadow region (x=305, y=205 is outside 100..300 x 50..200 clip):
  // self ops emitted, child & clip/scroll cleanly pruned!
  let shadow_only_dmg = [@math.Rect::new(304.0, 204.0, 6.0, 6.0)]
  let shadow_frame = @display_list.build_display_list(scene, shadow_only_dmg)
  assert_true(shadow_frame.is_stack_balanced())
  assert_eq(shadow_frame.op_count(), 6) // PushT + 4 self draws + PopT (no PushClip, no child)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "all VisualKind, ClipShape, and OpacityLayer/BlendMode emission" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Layer container with BlendMode::Multiply and ClipShape::Path.
  let clip_path = @primitive.VectorPath::from_circle(
    @math.Vec2::new(100.0, 100.0),
    90.0,
  )
  let layer = scene.create_node(
    visual=@primitive.NodeVisual::container(
      opacity=0.8,
      blend_mode=@primitive.BlendMode::Multiply,
      clip=@primitive.ClipShape::path(clip_path),
    ),
    rect=@math.Rect::new(10.0, 20.0, 200.0, 200.0),
  )
  assert_true(scene.append_child(root, layer))

  // Free-form Path node (default empty layout rect) with fill + stroke.
  let pb = @primitive.VectorPathBuilder::new(
    fill_rule=@primitive.FillRule::EvenOdd,
  )
  pb.move_to(@math.Vec2::new(10.0, 10.0))
  pb.line_to(@math.Vec2::new(80.0, 10.0))
  pb.quad_to(@math.Vec2::new(90.0, 50.0), @math.Vec2::new(45.0, 80.0))
  pb.close()
  let free_path = pb.build()
  let path_node = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::new(
        free_path,
        fill=@primitive.Paint::solid(@math.Color::from_rgb8(20, 180, 90)),
        stroke=Some(
          @primitive.StrokeStyle::solid(3.0, @math.Color::from_rgb8(10, 40, 20)),
        ),
      ),
    ),
  )
  assert_true(scene.append_child(layer, path_node))

  // TextRun node with ShapedTextId + first_baseline + Underline decoration.
  let text_vis = @primitive.TextRunVisual::new(
    @math.Color::from_rgb8(20, 20, 20),
    decoration=@primitive.TextDecoration::Underline,
    decoration_color=Some(@math.Color::from_rgb8(200, 30, 30)),
    decoration_thickness=1.5,
  )
  let text_node = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(text_vis),
    rect=@math.Rect::new(20.0, 90.0, 120.0, 24.0),
  )
  assert_true(
    scene.set_shaped_text(text_node, @primitive.ShapedTextId::from_raw(42)),
  )
  assert_true(scene.set_first_baseline(text_node, Some(18.5)))
  assert_true(scene.append_child(layer, text_node))

  // Image node with source_rect, Cover fit, and rounded corners, plus opacity=1.0 BlendMode::Screen.
  let img_vis = @primitive.ImageVisual::new(
    @primitive.ImageId::from_raw(9),
    source_rect=Some(@math.Rect::new(4.0, 4.0, 64.0, 64.0)),
    fit=@primitive.ImageFit::Cover,
    radii=@math.CornerRadii::uniform(8.0),
  )
  let img_node = scene.create_node(
    visual=@primitive.NodeVisual::from_image(
      img_vis,
      blend_mode=@primitive.BlendMode::Screen,
    ),
    rect=@math.Rect::new(100.0, 20.0, 60.0, 60.0),
  )
  assert_true(scene.append_child(layer, img_node))

  let dmg = scene.flush_frame()
  let frame = @display_list.build_display_list(scene, dmg)
  assert_true(frame.is_stack_balanced())

  let mut saw_layer_multiply = false
  let mut saw_layer_screen = false
  let mut saw_clip_path = false
  let mut saw_path_fill = false
  let mut saw_path_stroke = false
  let mut saw_text = false
  let mut saw_image = false

  let ops = frame.ops()
  for i = 0; i < ops.length(); i = i + 1 {
    match ops[i] {
      @display_list.RenderOp::PushOpacityLayer(
        opacity~,
        bounds~,
        blend_mode=@primitive.BlendMode::Multiply
      ) => {
        assert_true(approx_eq(opacity, 0.8))
        assert_true(!bounds.is_empty())
        saw_layer_multiply = true
      }
      @display_list.RenderOp::PushOpacityLayer(
        opacity~,
        bounds~,
        blend_mode=@primitive.BlendMode::Screen
      ) => {
        assert_true(approx_eq(opacity, 1.0))
        assert_true(!bounds.is_empty())
        saw_layer_screen = true
      }
      @display_list.RenderOp::PushClipPath(p) => {
        assert_eq(p, clip_path)
        saw_clip_path = true
      }
      @display_list.RenderOp::DrawPathFill(p, _) => {
        assert_eq(p, free_path)
        saw_path_fill = true
      }
      @display_list.RenderOp::DrawPathStroke(p, _) => {
        assert_eq(p, free_path)
        saw_path_stroke = true
      }
      @display_list.RenderOp::DrawTextRun(
        shaped_text~,
        bounds~,
        baseline~,
        style~
      ) => {
        assert_eq(shaped_text, @primitive.ShapedTextId::from_raw(42))
        assert_eq(bounds, @math.Rect::new(0.0, 0.0, 120.0, 24.0))
        assert_eq(baseline, Some(18.5))
        assert_eq(style, text_vis)
        saw_text = true
      }
      @display_list.RenderOp::DrawImage(
        image~,
        dest_rect~,
        source_rect~,
        fit~,
        radii~
      ) => {
        assert_eq(image, @primitive.ImageId::from_raw(9))
        assert_eq(dest_rect, @math.Rect::new(0.0, 0.0, 60.0, 60.0))
        assert_eq(source_rect, Some(@math.Rect::new(4.0, 4.0, 64.0, 64.0)))
        assert_eq(fit, @primitive.ImageFit::Cover)
        assert_eq(radii, @math.CornerRadii::uniform(8.0))
        saw_image = true
      }
      _ => ()
    }
  }
  assert_true(saw_layer_multiply)
  assert_true(saw_layer_screen)
  assert_true(saw_clip_path)
  assert_true(saw_path_fill)
  assert_true(saw_path_stroke)
  assert_true(saw_text)
  assert_true(saw_image)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "early-exit branches (hidden, opacity=0, empty clips, singular transforms, invalid text/image, gap rollback) preserve strict stack balance" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 1. Hidden container with visible child.
  let hidden_grp = scene.create_node(
    visible=false,
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  let hidden_child = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, hidden_grp))
  assert_true(scene.append_child(hidden_grp, hidden_child))

  // 2. Transparent container (opacity=0.0) with visible child.
  let trans_grp = scene.create_node(
    visual=@primitive.NodeVisual::container(opacity=0.0),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  let trans_child = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, trans_grp))
  assert_true(scene.append_child(trans_grp, trans_child))

  // 3. Empty ClipShape::Rect, RoundedRect, and Path containers with children.
  let empty_clip_shapes : Array[@primitive.ClipShape] = [
    @primitive.ClipShape::rect(@math.Rect::empty()),
    @primitive.ClipShape::rounded_rect(@math.RoundedRect::empty()),
    @primitive.ClipShape::path(@primitive.VectorPath::empty()),
  ]
  for i = 0; i < empty_clip_shapes.length(); i = i + 1 {
    let grp = scene.create_node(
      visual=@primitive.NodeVisual::container(
        opacity=0.5,
        clip=empty_clip_shapes[i],
      ),
      rect=@math.Rect::new(10.0, 10.0, 80.0, 80.0),
    )
    let ch = scene.create_node(
      visual=red_box(),
      rect=@math.Rect::new(5.0, 5.0, 40.0, 40.0),
    )
    assert_true(scene.append_child(root, grp))
    assert_true(scene.append_child(grp, ch))
  }

  // 4. Singular scale(0, 0) and near-singular scale(1e-20, 1e-20) on huge box.
  let singular_node = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0),
    local_transform=@math.Transform2D::scale(0.0, 0.0),
  )
  let singular_child = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, singular_node))
  assert_true(scene.append_child(singular_node, singular_child))

  // Near-singular anisotropic matrix: |det| = 1e-15 <= 1e-12 * norm_sq so
  // `world_self_transform.inverse()` returns `None`, even though the mapped
  // world AABB `(100x100)` is non-empty and passes the damage gate!
  let near_singular = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(10.0, 10.0, 100.0, 1.0e17),
    local_transform=@math.Transform2D::scale(1.0, 1.0e-15),
  )
  assert_true(scene.append_child(root, near_singular))

  // 5. TextRun with invalid ShapedTextId::none() and Image with ImageId::none().
  let bad_text = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(@math.Color::black()),
      opacity=0.7,
    ),
    rect=@math.Rect::new(0.0, 0.0, 80.0, 20.0),
  )
  let bad_img = scene.create_node(
    visual=@primitive.NodeVisual::from_image(
      @primitive.ImageVisual::new(@primitive.ImageId::none()),
      opacity=0.7,
    ),
    rect=@math.Rect::new(0.0, 30.0, 80.0, 20.0),
  )
  assert_true(scene.append_child(root, bad_text))
  assert_true(scene.append_child(root, bad_img))

  // 6. Clipped, scrolled, opacity-layered container with 2 distant siblings;
  // damage falls solely in the empty gap between them -> full rollback (0 ops).
  let gap_container = scene.create_node(
    visual=@primitive.NodeVisual::container(
      opacity=0.6,
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 300.0, 100.0)),
    ),
    rect=@math.Rect::new(500.0, 0.0, 300.0, 100.0),
    scroll_offset=@math.Vec2::new(5.0, 0.0),
  )
  let left_sib = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(0.0, 0.0, 40.0, 40.0),
  )
  let right_sib = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(250.0, 0.0, 40.0, 40.0),
  )
  assert_true(scene.append_child(root, gap_container))
  assert_true(scene.append_child(gap_container, left_sib))
  assert_true(scene.append_child(gap_container, right_sib))

  ignore(scene.flush_frame())

  // Full damage over early-exit region (0..400, 0..400): zero draws emitted, 0 shell ops!
  let f_early = @display_list.build_display_list(scene, [
    @math.Rect::new(0.0, 0.0, 400.0, 400.0),
  ])
  assert_true(f_early.is_stack_balanced())
  assert_eq(f_early.op_count(), 0)

  // Damage strictly in the gap between left_sib (500..535) and right_sib (745..785):
  let f_gap = @display_list.build_display_list(scene, [
    @math.Rect::new(600.0, 10.0, 20.0, 20.0),
  ])
  assert_true(f_gap.is_stack_balanced())
  assert_eq(f_gap.op_count(), 0)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "Double precision at 1e7 px virtual scroll and HiDPI 1x/2x cumulative edge pixel snapping" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Virtual scroll viewport at fractional offset (10.3, 0.0), scrolled by 1e7 px vertically.
  let scroller = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(
        @math.Rect::new(10.3, 5.7, 200.5, 100.5),
      ),
    ),
    rect=@math.Rect::new(10.3, 0.0, 250.0, 120.0),
    scroll_offset=@math.Vec2::new(0.0, 10_000_000.0),
  )
  // Two adjacent 50.5px siblings deep inside 1e7 px virtual list.
  let sib_a = scene.create_node(
    visual=color_box(200, 40, 40),
    rect=@math.Rect::new(10.3, 10_000_042.25, 50.5, 30.25),
  )
  let sib_b = scene.create_node(
    visual=color_box(40, 80, 200),
    rect=@math.Rect::new(60.8, 10_000_042.25, 50.5, 30.25),
  )
  // Ultra-thin sub-pixel primitive (world X = [130.0, 130.1]) that collapses
  // under both 1x and 2x pixel snapping (L-04).
  let hairline = scene.create_node(
    visual=color_box(10, 10, 10),
    rect=@math.Rect::new(119.7, 10_000_050.0, 0.1, 20.0),
  )
  // Rotated node should stay unsnapped even when pixel_snap_scale is enabled.
  let rotated = scene.create_node(
    visual=color_box(20, 180, 60),
    rect=@math.Rect::new(140.25, 10_000_042.25, 20.5, 10.5),
    local_transform=@math.Transform2D::rotate(0.5),
  )

  assert_true(scene.append_child(root, scroller))
  assert_true(scene.append_child(scroller, sib_a))
  assert_true(scene.append_child(scroller, sib_b))
  assert_true(scene.append_child(scroller, hairline))
  assert_true(scene.append_child(scroller, rotated))

  let dmg = scene.flush_frame()

  // 1. Unsnapped: exact Double precision at 1e7 px.
  let f_raw = @display_list.build_display_list(scene, dmg)
  assert_true(f_raw.is_stack_balanced())
  assert_true(!f_raw.is_pixel_snapped())
  let interp_raw = interpret_ops(f_raw.ops())
  assert_eq(interp_raw.drawn_rects.length(), 4)
  assert_true(approx_eq(interp_raw.drawn_rects[0].world_rect.min_x(), 20.6))
  assert_true(approx_eq(interp_raw.drawn_rects[0].world_rect.min_y(), 42.25))
  assert_true(approx_eq(interp_raw.drawn_rects[0].world_rect.max_x(), 71.1))
  assert_true(approx_eq(interp_raw.drawn_rects[1].world_rect.min_x(), 71.1))
  assert_true(approx_eq(interp_raw.drawn_rects[1].world_rect.max_x(), 121.6))

  // 2. 1x pixel snapping: adjacent siblings close seamlessly, hairline collapses & is skipped,
  // non-zero-origin ClipShape::Rect snaps accurately in world space, rotated stays unsnapped.
  let f_1x = @display_list.build_display_list(
    scene,
    dmg,
    config=@display_list.DisplayListConfig::with_pixel_snap(1.0),
  )
  assert_true(f_1x.is_stack_balanced())
  assert_true(f_1x.is_pixel_snapped())
  let interp_1x = interpret_ops(f_1x.ops())
  // hairline collapsed to empty and was skipped -> 3 drawn rects (sib_a, sib_b, rotated).
  assert_eq(interp_1x.drawn_rects.length(), 3)
  let a1 = interp_1x.drawn_rects[0].world_rect
  let b1 = interp_1x.drawn_rects[1].world_rect
  assert_true(approx_eq(a1.min_x(), 21.0))
  assert_true(approx_eq(a1.max_x(), 71.0))
  assert_true(approx_eq(b1.min_x(), 71.0))
  assert_true(approx_eq(b1.max_x(), 122.0))
  assert_true(approx_eq(a1.max_x(), b1.min_x()))
  assert_true(approx_eq(a1.min_y(), 42.0))
  assert_true(approx_eq(a1.max_y(), 73.0))

  // Non-zero local origin ClipShape::Rect(10.3, 5.7, 200.5, 100.5) at parent (10.3, 0.0):
  // world rect = (20.6, 5.7, 200.5, 100.5) -> max = (221.1, 106.2) -> snapped = (21, 6, 200, 100).
  assert_eq(interp_1x.world_clips.length(), 1)
  assert_true(approx_eq(interp_1x.world_clips[0].min_x(), 21.0))
  assert_true(approx_eq(interp_1x.world_clips[0].min_y(), 6.0))
  assert_true(approx_eq(interp_1x.world_clips[0].max_x(), 221.0))
  assert_true(approx_eq(interp_1x.world_clips[0].max_y(), 106.0))

  // Rotated node kept exact unsnapped local rect (0, 0, 20.5, 10.5).
  let mut found_rotated_exact = false
  let ops_1x = f_1x.ops()
  for i = 0; i < ops_1x.length(); i = i + 1 {
    match ops_1x[i] {
      @display_list.RenderOp::DrawRectFill(r, p) =>
        if p == @primitive.Paint::solid(@math.Color::from_rgb8(20, 180, 60)) {
          assert_eq(r, @math.Rect::new(0.0, 0.0, 20.5, 10.5))
          found_rotated_exact = true
        }
      _ => ()
    }
  }
  assert_true(found_rotated_exact)

  // 3. 2x Retina pixel snapping: edges land on exact 0.5 logical px increments & close cleanly.
  let f_2x = @display_list.build_display_list(
    scene,
    dmg,
    config=@display_list.DisplayListConfig::with_pixel_snap(2.0),
  )
  assert_true(f_2x.is_stack_balanced())
  let interp_2x = interpret_ops(f_2x.ops())
  let a2 = interp_2x.drawn_rects[0].world_rect
  let b2 = interp_2x.drawn_rects[1].world_rect
  assert_true(approx_eq(a2.min_x(), 20.5))
  assert_true(approx_eq(a2.max_x(), 71.0))
  assert_true(approx_eq(b2.min_x(), 71.0))
  assert_true(approx_eq(b2.max_x(), 121.5))
  assert_true(approx_eq(a2.max_x(), b2.min_x()))
  // At 2x, 0.1px hairline at world x=130.0..130.1 -> round(260.0)/2=130.0, round(260.2)/2=130.0 -> still collapses!
  assert_eq(interp_2x.drawn_rects.length(), 3)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "L-04: sub-pixel ClipShape::RoundedRect collapse under pixel snapping skips children cleanly" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Container with a 0.2px-wide rounded clip rect that collapses under 1x snapping.
  let tiny_clip = @math.RoundedRect::uniform(
    @math.Rect::new(10.0, 10.0, 0.2, 50.0),
    2.0,
  )
  let grp = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rounded_rect(tiny_clip),
    ),
    rect=@math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  let ch = scene.create_node(
    visual=red_box(),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, grp))
  assert_true(scene.append_child(grp, ch))
  let dmg = scene.flush_frame()

  let f_raw = @display_list.build_display_list(scene, dmg)
  assert_true(f_raw.is_stack_balanced())
  assert_true(f_raw.op_count() > 0)

  let f_snapped = @display_list.build_display_list(
    scene,
    dmg,
    config=@display_list.DisplayListConfig::with_pixel_snap(1.0),
  )
  assert_true(f_snapped.is_stack_balanced())
  assert_eq(f_snapped.op_count(), 0)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "adversarial: styled/clipped/scrolled root, transform_origin + OpacityLayer bounds, and unclipped parent skipped when only child is damaged" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 1. Non-default root with visual, opacity, clip, rect offset, and scroll_offset.
  assert_true(scene.set_rect(root, @math.Rect::new(10.0, 20.0, 400.0, 300.0)))
  assert_true(
    scene.set_visual(
      root,
      @primitive.NodeVisual::from_box(
        @primitive.BoxVisual::solid(@math.Color::from_rgb8(245, 245, 245)),
        opacity=0.9,
        clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 400.0, 300.0)),
      ),
    ),
  )
  assert_true(scene.set_scroll_offset(root, @math.Vec2::new(5.0, 10.0)))

  // 2. Unclipped parent box at (0, 0, 50, 50) with opacity=0.5, transform_origin=(25, 25),
  // local scale(2, 2), and an overflowing child at (120, 0, 30, 30).
  let parent = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 50, 50)),
      opacity=0.5,
    ),
    rect=@math.Rect::new(20.0, 20.0, 50.0, 50.0),
    transform_origin=@math.Vec2::new(25.0, 25.0),
    local_transform=@math.Transform2D::scale(2.0, 2.0),
  )
  let overflow_child = scene.create_node(
    visual=color_box(30, 60, 220),
    rect=@math.Rect::new(120.0, 0.0, 30.0, 30.0),
  )
  assert_true(scene.append_child(root, parent))
  assert_true(scene.append_child(parent, overflow_child))

  let full_dmg = scene.flush_frame()
  let full_frame = @display_list.build_display_list(scene, full_dmg)
  assert_true(full_frame.is_stack_balanced())
  assert_true(full_frame.op_at(0) is Some(_))
  assert_eq(full_frame.op_at(-1), None)
  assert_eq(full_frame.op_at(full_frame.op_count()), None)

  let full_interp = interpret_ops(full_frame.ops())
  assert_eq(full_interp.drawn_rects.length(), 3)
  assert_eq(
    Some(full_interp.drawn_rects[1].world_transform),
    scene.world_self_transform(parent),
  )
  assert_eq(
    Some(full_interp.drawn_rects[2].world_transform),
    scene.world_self_transform(overflow_child),
  )
  assert_eq(full_interp.drawn_rects[2].layer_depth, 2)

  // Damage ONLY the overflowing child (outside parent's own box, inside root):
  // root self box still intersects, parent's own box is skipped, yet parent's
  // transform & opacity layer wrap the child cleanly!
  let child_world = scene.rendered_world_aabb(overflow_child).unwrap()
  let child_only_frame = @display_list.build_display_list(scene, [child_world])
  assert_true(child_only_frame.is_stack_balanced())
  let child_interp = interpret_ops(child_only_frame.ops())
  // Root box + overflow_child drawn (2); parent's red box skipped!
  assert_eq(child_interp.drawn_rects.length(), 2)
  assert_eq(
    child_interp.drawn_rects[1].paint,
    @primitive.Paint::solid(@math.Color::from_rgb8(30, 60, 220)),
  )
  assert_eq(
    Some(child_interp.drawn_rects[1].world_transform),
    scene.world_self_transform(overflow_child),
  )
  assert_eq(child_interp.drawn_rects[1].layer_depth, 2)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
