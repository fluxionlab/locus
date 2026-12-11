///|
fn add_cubic_circle(
  builder : @locus.VectorPathBuilder,
  cx : Double,
  cy : Double,
  r : Double,
  clockwise : Bool,
) -> Unit {
  let k = 0.5522847498307936 * r
  if clockwise {
    builder.move_to(@locus.Vec2::new(cx + r, cy))
    builder.cubic_to(
      @locus.Vec2::new(cx + r, cy + k),
      @locus.Vec2::new(cx + k, cy + r),
      @locus.Vec2::new(cx, cy + r),
    )
    builder.cubic_to(
      @locus.Vec2::new(cx - k, cy + r),
      @locus.Vec2::new(cx - r, cy + k),
      @locus.Vec2::new(cx - r, cy),
    )
    builder.cubic_to(
      @locus.Vec2::new(cx - r, cy - k),
      @locus.Vec2::new(cx - k, cy - r),
      @locus.Vec2::new(cx, cy - r),
    )
    builder.cubic_to(
      @locus.Vec2::new(cx + k, cy - r),
      @locus.Vec2::new(cx + r, cy - k),
      @locus.Vec2::new(cx + r, cy),
    )
    builder.close()
  } else {
    builder.move_to(@locus.Vec2::new(cx + r, cy))
    builder.cubic_to(
      @locus.Vec2::new(cx + r, cy - k),
      @locus.Vec2::new(cx + k, cy - r),
      @locus.Vec2::new(cx, cy - r),
    )
    builder.cubic_to(
      @locus.Vec2::new(cx - k, cy - r),
      @locus.Vec2::new(cx - r, cy - k),
      @locus.Vec2::new(cx - r, cy),
    )
    builder.cubic_to(
      @locus.Vec2::new(cx - r, cy + k),
      @locus.Vec2::new(cx - k, cy + r),
      @locus.Vec2::new(cx, cy + r),
    )
    builder.cubic_to(
      @locus.Vec2::new(cx + k, cy + r),
      @locus.Vec2::new(cx + r, cy + k),
      @locus.Vec2::new(cx + r, cy),
    )
    builder.close()
  }
}

///|
fn canvas_rect_covered(
  target : @locus.Rect,
  damage : Array[@locus.Rect],
) -> Bool {
  if target.is_empty() {
    return true
  }
  for r in damage {
    if r.contains_rect(target) {
      return true
    }
  }
  false
}

///|
test "canvas e2e: 1e7 px huge-world pan/zoom precision, 2x pixel-snapped seam-free siblings, and f64 Wire round-trip" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let scope = rt.create_scope()

  // 1) Huge-world pan + zoom round-trip precision at 1e7 px scale.
  let camera = scene.create_node(
    visual=@locus.NodeVisual::container(),
    rect=@locus.Rect::new(0.0, 0.0, 1280.0, 720.0),
    local_transform=@locus.Transform2D::scale_uniform(2.5).compose(
      @locus.Transform2D::translate(-10000000.0, -10000000.0),
    ),
    scope~,
  )
  let artboard = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(64, 140, 220)),
    ),
    rect=@locus.Rect::new(10000120.5, 10000080.25, 200.0, 100.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), camera))
  assert_true(scene.append_child(camera, artboard))
  let _ = scene.flush_frame()

  let local_pt = @locus.Vec2::new(37.75, 19.125)
  let world_pt = scene.local_to_world_point(artboard, local_pt).unwrap()
  // Expected world: ((10000120.5 + 37.75) - 10000000.0) * 2.5 = 158.25 * 2.5 = 395.625
  //                 ((10000080.25 + 19.125) - 10000000.0) * 2.5 = 99.375 * 2.5 = 248.4375
  assert_true((world_pt.x() - 395.625).abs() < 1.0e-6)
  assert_true((world_pt.y() - 248.4375).abs() < 1.0e-6)
  let back_local = scene.world_to_local_point(artboard, world_pt).unwrap()
  assert_true((back_local.x() - local_pt.x()).abs() < 1.0e-6)
  assert_true((back_local.y() - local_pt.y()).abs() < 1.0e-6)

  // Hit-test directly in zoomed huge-world space.
  let hit = @locus.hit_test(scene, world_pt)
  assert_eq(hit.map(fn(h) { h.target() }), Some(artboard))
  let hit_local = hit.unwrap().local_pos()
  assert_true((hit_local.x() - local_pt.x()).abs() < 1.0e-6)
  assert_true((hit_local.y() - local_pt.y()).abs() < 1.0e-6)

  // 2) Translation-only 1e7 px virtual scroll with 2x pixel-snapped adjacent fractional siblings (0 crack, 0 overlap) + lossless f64 Wire round-trip.
  let vscroll = scene.create_node(
    visual=@locus.NodeVisual::container(),
    rect=@locus.Rect::new(0.0, 0.0, 1280.0, 720.0),
    scroll_offset=@locus.Vec2::new(10000000.0, 10000000.0),
    scope~,
  )
  let left_tile = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(200, 80, 80)),
    ),
    rect=@locus.Rect::new(10000010.3, 10000020.2, 50.4, 40.6),
    scope~,
  )
  let right_tile = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(80, 200, 120)),
    ),
    rect=@locus.Rect::new(10000060.7, 10000020.2, 50.3, 40.6),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), vscroll))
  assert_true(scene.append_child(vscroll, left_tile))
  assert_true(scene.append_child(vscroll, right_tile))

  let cfg_2x = @locus.DisplayListConfig::with_pixel_snap(2.0)
  let frame = @locus.render_frame(
    scene,
    viewport=@locus.Rect::new(0.0, 0.0, 1280.0, 720.0),
    config=cfg_2x,
  )
  assert_true(frame.is_pixel_snapped())
  assert_true(frame.is_stack_balanced())

  // Extract snapped DrawRectFill rects for left_tile and right_tile (pushed under their world transforms).
  let drawn_world_rects : Array[@locus.Rect] = []
  let transform_stack : Array[@locus.Transform2D] = []
  let mut cur_xf = @locus.Transform2D::identity()
  for op in frame.ops() {
    match op {
      @locus.RenderOp::PushTransform(xf) => {
        transform_stack.push(cur_xf)
        cur_xf = xf
      }
      @locus.RenderOp::PopTransform => cur_xf = transform_stack.pop().unwrap()
      @locus.RenderOp::DrawRectFill(r, paint) =>
        if paint == @locus.Paint::solid(@locus.Color::from_rgb8(200, 80, 80)) ||
          paint == @locus.Paint::solid(@locus.Color::from_rgb8(80, 200, 120)) {
          drawn_world_rects.push(cur_xf.transform_rect_aabb(r))
        }
      _ => ()
    }
  }
  assert_eq(drawn_world_rects.length(), 2)
  let left_w = drawn_world_rects[0]
  let right_w = drawn_world_rects[1]
  // Exact seam closure: left.max_x == right.min_x with 0 crack and 0 overlap on 0.5px physical grid.
  assert_eq(left_w.max_x(), right_w.min_x())
  assert_eq(left_w.min_y(), right_w.min_y())
  assert_eq(left_w.max_y(), right_w.max_y())
  let scaled_seam = left_w.max_x() * 2.0
  assert_eq(scaled_seam, scaled_seam.round())

  // Wire f64 lossless round-trip & 8-byte alignment check.
  let wire = @locus.encode_frame(frame)
  assert_eq(wire.length() % @locus.WIRE_ALIGNMENT, 0)
  match @locus.inspect_wire_layout(wire) {
    Ok((hdr, spans)) => {
      assert_true(hdr.is_pixel_snapped())
      for span in spans {
        assert_true(span.is_aligned())
        assert_eq(span.byte_offset() % @locus.WIRE_ALIGNMENT, 0)
      }
    }
    Err(_) =>
      fail("inspect_wire_layout failed on huge-world pixel-snapped frame")
  }
  assert_eq(@locus.decode_frame(wire), Ok(frame))

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "canvas e2e: nested four-corner RoundedRect clips, explicit QuadTo/CubicTo Bezier paths, EvenOdd & NonZero fill rules" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let scope = rt.create_scope()

  // Outer clip container (0, 0, 320, 320) with asymmetric 4-corner radii (TL=56, TR=16, BR=40, BL=24).
  let outer_clip = scene.create_node(
    visual=@locus.NodeVisual::container(
      clip=@locus.ClipShape::rounded_rect(
        @locus.RoundedRect::new(
          @locus.Rect::new(0.0, 0.0, 320.0, 320.0),
          @locus.CornerRadii::from_corners(56.0, 16.0, 40.0, 24.0),
        ),
      ),
    ),
    rect=@locus.Rect::new(0.0, 0.0, 320.0, 320.0),
    scope~,
  )
  // Inner nested clip container (20, 20, 280, 280) with distinct asymmetric 4-corner radii (TL=30, TR=50, BR=20, BL=44).
  let inner_clip = scene.create_node(
    visual=@locus.NodeVisual::container(
      clip=@locus.ClipShape::rounded_rect(
        @locus.RoundedRect::new(
          @locus.Rect::new(0.0, 0.0, 280.0, 280.0),
          @locus.CornerRadii::from_corners(30.0, 50.0, 20.0, 44.0),
        ),
      ),
    ),
    rect=@locus.Rect::new(20.0, 20.0, 280.0, 280.0),
    scope~,
  )
  // Full-bleed background box inside outer clip to detect outer TL corner cut-off.
  let outer_bg = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(24, 28, 36)),
    ),
    rect=@locus.Rect::new(0.0, 0.0, 320.0, 320.0),
    scope~,
  )
  // Full-bleed background box inside inner clip to detect inner TR corner cut-off and hollow path pass-through.
  let inner_bg = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(36, 42, 54)),
    ),
    rect=@locus.Rect::new(0.0, 0.0, 280.0, 280.0),
    scope~,
  )

  // Path A: Explicit QuadTo + CubicTo closed freeform Bezier curve (L-01).
  let b_curve = @locus.VectorPathBuilder::new(
    fill_rule=@locus.FillRule::NonZero,
  )
  b_curve.move_to(@locus.Vec2::new(20.0, 140.0))
  b_curve.quad_to(@locus.Vec2::new(140.0, 10.0), @locus.Vec2::new(260.0, 140.0))
  b_curve.cubic_to(
    @locus.Vec2::new(260.0, 250.0),
    @locus.Vec2::new(20.0, 250.0),
    @locus.Vec2::new(20.0, 140.0),
  )
  b_curve.close()
  let curve_path = b_curve.build()
  let bezier_node = scene.create_node(
    visual=@locus.NodeVisual::from_path(
      @locus.PathVisual::new(
        curve_path,
        fill=@locus.Paint::solid(@locus.Color::from_rgb8(136, 192, 208)),
        stroke=Some(
          @locus.StrokeStyle::solid(2.0, @locus.Color::from_rgb8(236, 239, 244)),
        ),
      ),
    ),
    rect=@locus.Rect::new(0.0, 0.0, 280.0, 280.0),
    scope~,
  )

  assert_true(scene.append_child(scene.root(), outer_clip))
  assert_true(scene.append_child(outer_clip, outer_bg))
  assert_true(scene.append_child(outer_clip, inner_clip))
  assert_true(scene.append_child(inner_clip, inner_bg))
  assert_true(scene.append_child(inner_clip, bezier_node))

  // Path B (EvenOdd self-intersecting 5-point star) on a sibling canvas region (x=360..640).
  let star_bg = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(40, 44, 52)),
    ),
    rect=@locus.Rect::new(360.0, 20.0, 280.0, 280.0),
    scope~,
  )
  let b_star = @locus.VectorPathBuilder::new(fill_rule=@locus.FillRule::EvenOdd)
  b_star.move_to(@locus.Vec2::new(140.0, 40.0))
  b_star.line_to(@locus.Vec2::new(198.7785, 220.9017))
  b_star.line_to(@locus.Vec2::new(44.8943, 109.0983))
  b_star.line_to(@locus.Vec2::new(235.1057, 109.0983))
  b_star.line_to(@locus.Vec2::new(81.2215, 220.9017))
  b_star.close()
  let star_node = scene.create_node(
    visual=@locus.NodeVisual::from_path(
      @locus.PathVisual::filled(
        b_star.build(),
        @locus.Paint::solid(@locus.Color::from_rgb8(235, 203, 139)),
      ),
    ),
    rect=@locus.Rect::new(360.0, 20.0, 280.0, 280.0),
    scope~,
  )

  // Path C (NonZero same-direction CW+CW concentric circles -> solid center) at (20, 360, 220, 220).
  let nz_solid_bg = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(40, 44, 52)),
    ),
    rect=@locus.Rect::new(20.0, 360.0, 220.0, 220.0),
    scope~,
  )
  let b_solid = @locus.VectorPathBuilder::new(
    fill_rule=@locus.FillRule::NonZero,
  )
  add_cubic_circle(b_solid, 110.0, 110.0, 80.0, true)
  add_cubic_circle(b_solid, 110.0, 110.0, 40.0, true)
  let nz_solid_node = scene.create_node(
    visual=@locus.NodeVisual::from_path(
      @locus.PathVisual::filled(
        b_solid.build(),
        @locus.Paint::solid(@locus.Color::from_rgb8(163, 190, 140)),
      ),
    ),
    rect=@locus.Rect::new(20.0, 360.0, 220.0, 220.0),
    scope~,
  )

  // Path D (NonZero opposite-direction CW+CCW concentric circles -> hollow center) at (280, 360, 220, 220).
  let nz_hole_bg = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(40, 44, 52)),
    ),
    rect=@locus.Rect::new(280.0, 360.0, 220.0, 220.0),
    scope~,
  )
  let b_hole = @locus.VectorPathBuilder::new(fill_rule=@locus.FillRule::NonZero)
  add_cubic_circle(b_hole, 110.0, 110.0, 80.0, true)
  add_cubic_circle(b_hole, 110.0, 110.0, 40.0, false)
  let nz_hole_node = scene.create_node(
    visual=@locus.NodeVisual::from_path(
      @locus.PathVisual::filled(
        b_hole.build(),
        @locus.Paint::solid(@locus.Color::from_rgb8(191, 97, 106)),
      ),
    ),
    rect=@locus.Rect::new(280.0, 360.0, 220.0, 220.0),
    scope~,
  )

  assert_true(scene.append_child(scene.root(), star_bg))
  assert_true(scene.append_child(scene.root(), star_node))
  assert_true(scene.append_child(scene.root(), nz_solid_bg))
  assert_true(scene.append_child(scene.root(), nz_solid_node))
  assert_true(scene.append_child(scene.root(), nz_hole_bg))
  assert_true(scene.append_child(scene.root(), nz_hole_node))

  let frame = @locus.render_frame(
    scene,
    viewport=@locus.Rect::new(0.0, 0.0, 800.0, 700.0),
  )
  assert_true(frame.is_stack_balanced())

  // Verify nested PushClipRoundedRect / PopClip (depth == 2) and DrawPathFill / DrawPathStroke ops, including QuadTo & CubicTo commands.
  let mut clip_depth = 0
  let mut max_clip_depth = 0
  let mut push_rrect_clips = 0
  let mut pop_clips = 0
  let mut path_fills = 0
  let mut path_strokes = 0
  let mut saw_quad_to = false
  let mut saw_cubic_to = false

  for op in frame.ops() {
    match op {
      @locus.RenderOp::PushClipRoundedRect(_) => {
        push_rrect_clips = push_rrect_clips + 1
        clip_depth = clip_depth + 1
        if clip_depth > max_clip_depth {
          max_clip_depth = clip_depth
        }
      }
      @locus.RenderOp::PopClip => {
        pop_clips = pop_clips + 1
        clip_depth = clip_depth - 1
      }
      @locus.RenderOp::DrawPathFill(p, _) => {
        path_fills = path_fills + 1
        for cmd in p.commands() {
          match cmd {
            @locus.PathCommand::QuadTo(_, _) => saw_quad_to = true
            @locus.PathCommand::CubicTo(_, _, _) => saw_cubic_to = true
            _ => ()
          }
        }
      }
      @locus.RenderOp::DrawPathStroke(_, _) => path_strokes = path_strokes + 1
      _ => ()
    }
  }
  assert_eq(clip_depth, 0)
  assert_eq(max_clip_depth, 2)
  assert_eq(push_rrect_clips, 2)
  assert_eq(pop_clips, 2)
  assert_eq(path_fills, 4)
  assert_eq(path_strokes, 1)
  assert_true(saw_quad_to)
  assert_true(saw_cubic_to)

  // Lossless Wire round-trip for nested rounded clips + QuadTo/CubicTo paths.
  let encoded = @locus.encode_frame(frame)
  assert_eq(@locus.decode_frame(encoded), Ok(frame))

  // Hit-testing assertions:
  // 1) Outer TL rounded corner cut-off (6, 6) -> clipped out completely (None).
  assert_eq(@locus.hit_test_xy(scene, 6.0, 6.0), None)
  // 2) Inner TR rounded corner cut-off (292, 28) -> inside outer_clip (hits outer_bg), clipped out of inner_clip (not inner_bg!).
  assert_eq(
    @locus.hit_test_xy(scene, 292.0, 28.0).map(fn(h) { h.target() }),
    Some(outer_bg),
  )
  // 3) Bezier QuadTo/CubicTo interior (world 160, 160 -> local 140, 140) hits bezier_node;
  //    above QuadTo peak (world 160, 65 -> local 140, 45) misses bezier_node and hits inner_bg!
  assert_eq(
    @locus.hit_test_xy(scene, 160.0, 160.0).map(fn(h) { h.target() }),
    Some(bezier_node),
  )
  assert_eq(
    @locus.hit_test_xy(scene, 160.0, 65.0).map(fn(h) { h.target() }),
    Some(inner_bg),
  )

  // 4) EvenOdd self-intersecting 5-point star: center (360+140, 20+140) is HOLLOW -> hits star_bg; top arm (360+140, 20+65) hits star_node.
  assert_eq(
    @locus.hit_test_xy(scene, 500.0, 160.0).map(fn(h) { h.target() }),
    Some(star_bg),
  )
  assert_eq(
    @locus.hit_test_xy(scene, 500.0, 85.0).map(fn(h) { h.target() }),
    Some(star_node),
  )

  // 5) NonZero concentric rings:
  //    - Same-direction CW+CW center (20+110, 360+110) is SOLID -> hits nz_solid_node.
  //    - Opposite-direction CW+CCW center (280+110, 360+110) is HOLLOW -> hits nz_hole_bg; annulus (280+170, 360+110) hits nz_hole_node.
  assert_eq(
    @locus.hit_test_xy(scene, 130.0, 470.0).map(fn(h) { h.target() }),
    Some(nz_solid_node),
  )
  assert_eq(
    @locus.hit_test_xy(scene, 390.0, 470.0).map(fn(h) { h.target() }),
    Some(nz_hole_bg),
  )
  assert_eq(
    @locus.hit_test_xy(scene, 450.0, 470.0).map(fn(h) { h.target() }),
    Some(nz_hole_node),
  )

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "canvas e2e: large blur-radius shadow zero-ghost-pixel damage across mutation, fast jump, hide, and unmount" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let scope = rt.create_scope()
  let viewport = @locus.Rect::new(0.0, 0.0, 1600.0, 1200.0)

  let big_shadow = @locus.BoxShadow::new(
    @locus.Vec2::new(12.0, 16.0),
    24.0,
    6.0,
    @locus.Color::from_rgba(0.0, 0.0, 0.0, 0.45),
  )
  let bigger_shadow = @locus.BoxShadow::new(
    @locus.Vec2::new(-18.0, 22.0),
    32.0,
    8.0,
    @locus.Color::from_rgba(0.0, 0.0, 0.0, 0.5),
  )
  let card = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(
        @locus.Color::from_rgb8(236, 239, 244),
        radii=@locus.CornerRadii::uniform(12.0),
        shadows=[big_shadow],
      ),
    ),
    rect=@locus.Rect::new(100.0, 100.0, 160.0, 100.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), card))
  let _ = scene.flush_frame(viewport~)

  // Confirm rendered_world_aabb strictly expands beyond bare geometry due to blur+spread+offset.
  let aabb_initial = scene.rendered_world_aabb(card).unwrap()
  let bare_rect = @locus.Rect::new(100.0, 100.0, 160.0, 100.0)
  assert_true(aabb_initial.min_x() < bare_rect.min_x() - 30.0)
  assert_true(aabb_initial.max_x() > bare_rect.max_x() + 40.0)
  assert_true(aabb_initial.min_y() < bare_rect.min_y() - 25.0)
  assert_true(aabb_initial.max_y() > bare_rect.max_y() + 45.0)

  // Stage 1: Multiple same-frame shadow/visual mutations must still cover original rendered_world_aabb AND final rendered_world_aabb.
  assert_true(
    scene.set_visual(
      card,
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(@locus.Color::from_rgb8(216, 222, 233), shadows=[
          bigger_shadow,
        ]),
      ),
    ),
  )
  assert_true(
    scene.set_visual(
      card,
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(@locus.Color::from_rgb8(229, 233, 240), shadows=[
          big_shadow,
        ]),
      ),
    ),
  )
  let dmg_mutate = scene.flush_frame(viewport~)
  let aabb_after_mutate = scene.rendered_world_aabb(card).unwrap()
  assert_true(canvas_rect_covered(aabb_initial, dmg_mutate))
  assert_true(canvas_rect_covered(aabb_after_mutate, dmg_mutate))

  // Stage 2: High-speed cross-screen jump -> old shadow ink bounds AND new shadow ink bounds both 100% covered as 2 separate rects.
  assert_true(
    scene.set_local_transform(
      card,
      @locus.Transform2D::translate(1000.0, 720.0),
    ),
  )
  let dmg_jump = scene.flush_frame(viewport~)
  let aabb_jumped = scene.rendered_world_aabb(card).unwrap()
  assert_eq(dmg_jump.length(), 2)
  assert_true(canvas_rect_covered(aabb_after_mutate, dmg_jump))
  assert_true(canvas_rect_covered(aabb_jumped, dmg_jump))

  // Stage 3: Hide via set_visible(false) -> previous full shadow ink bounds 100% covered, next frame static 0 damage.
  assert_true(scene.set_visible(card, false))
  let dmg_hide = scene.flush_frame(viewport~)
  assert_true(canvas_rect_covered(aabb_jumped, dmg_hide))
  assert_eq(scene.flush_frame(viewport~).length(), 0)

  // Stage 4: Show again, latch frame, then unmount via remove_node -> previous full shadow ink bounds 100% covered.
  assert_true(scene.set_visible(card, true))
  let _ = scene.flush_frame(viewport~)
  let aabb_before_remove = scene.rendered_world_aabb(card).unwrap()
  assert_true(scene.remove_node(card))
  let dmg_remove = scene.flush_frame(viewport~)
  assert_true(canvas_rect_covered(aabb_before_remove, dmg_remove))
  assert_eq(scene.flush_frame(viewport~).length(), 0)

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "canvas e2e: stationary pointer sync_hover auto Leave/Enter on animation move, hide, and unmount (non-bubbling)" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let scope = rt.create_scope()

  let canvas_bg = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(30, 34, 42)),
    ),
    rect=@locus.Rect::new(0.0, 0.0, 800.0, 600.0),
    scope~,
  )
  let layer_b = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(94, 129, 172)),
    ),
    rect=@locus.Rect::new(120.0, 120.0, 160.0, 160.0),
    scope~,
  )
  let layer_a = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(191, 97, 106)),
    ),
    rect=@locus.Rect::new(140.0, 140.0, 120.0, 120.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), canvas_bg))
  assert_true(scene.append_child(canvas_bg, layer_b))
  assert_true(scene.append_child(canvas_bg, layer_a))
  let _ = scene.flush_frame()

  let events : Array[(String, @locus.SceneNodeId, Bool)] = []
  let attach = fn(node : @locus.SceneNodeId) {
    ignore(
      router.on(
        node,
        @locus.PointerEventKind::Enter,
        fn(ctx) {
          let ev = ctx.event()
          events.push(("enter", ev.current_target(), ev.bubbles()))
        },
        scope~,
      ),
    )
    ignore(
      router.on(
        node,
        @locus.PointerEventKind::Leave,
        fn(ctx) {
          let ev = ctx.event()
          events.push(("leave", ev.current_target(), ev.bubbles()))
        },
        scope~,
      ),
    )
  }
  attach(canvas_bg)
  attach(layer_b)
  attach(layer_a)

  // Park stationary pointer pid=7 at (200, 200) -> hits topmost layer_a.
  let _ = router.dispatch(
    scene,
    @locus.PointerInput::move_to(@locus.Vec2::new(200.0, 200.0), pointer_id=7),
  )
  assert_eq(router.hover_target(7), Some(layer_a))
  assert_eq(events, [("enter", canvas_bg, false), ("enter", layer_a, false)])

  // 1) Animation moves layer_a away from stationary pointer -> Leave(layer_a), Enter(layer_b), LCA canvas_bg untouched, non-bubbling.
  events.clear()
  assert_true(
    scene.set_local_transform(
      layer_a,
      @locus.Transform2D::translate(350.0, 0.0),
    ),
  )
  let _ = scene.flush_frame()
  let sync1 = router.sync_hover(scene)
  assert_eq(router.hover_target(7), Some(layer_b))
  assert_eq(events, [("leave", layer_a, false), ("enter", layer_b, false)])
  for ev in sync1.events() {
    assert_false(ev.bubbles())
  }

  // 2) Hide layer_b under stationary pointer -> Leave(layer_b), hover falls back to canvas_bg.
  events.clear()
  assert_true(scene.set_visible(layer_b, false))
  let _ = scene.flush_frame()
  let _ = router.sync_hover(scene)
  assert_eq(router.hover_target(7), Some(canvas_bg))
  assert_eq(events, [("leave", layer_b, false)])

  // 3) Animate layer_a back under pointer, then unmount layer_a -> Leave(layer_a), hover falls back to canvas_bg.
  events.clear()
  assert_true(
    scene.set_local_transform(layer_a, @locus.Transform2D::identity()),
  )
  let _ = scene.flush_frame()
  let _ = router.sync_hover(scene)
  assert_eq(router.hover_target(7), Some(layer_a))
  assert_eq(events, [("enter", layer_a, false)])

  events.clear()
  assert_true(scene.remove_node(layer_a))
  let _ = scene.flush_frame()
  let _ = router.sync_hover(scene)
  assert_eq(router.hover_target(7), Some(canvas_bg))
  assert_eq(events, [("leave", layer_a, false)])

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
