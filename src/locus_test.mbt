///|
test "facade: workspace smoke check and math re-exports" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  scope.with_scope(() => {
    let opacity = @delta.atom(rt, 1.0)
    assert_eq(opacity.peek(), 1.0)
  })
  scope.dispose()
  assert_eq(@locus.version(), "0.1.0")
  assert_true(rt.diagnostics().is_clean())

  // Cover all 10 @math types through @locus only.
  let v : @locus.Vec2 = @locus.Vec2::new(10.0, 20.0)
  let sz : @locus.Size = @locus.Size::new(100.0, 40.0)
  let edges : @locus.Edges = @locus.Edges::all(4.0)
  let rect : @locus.Rect = @locus.Rect::from_origin_size(v, sz).outset(edges)
  let radii : @locus.CornerRadii = @locus.CornerRadii::uniform(8.0)
  let rrect : @locus.RoundedRect = @locus.RoundedRect::new(rect, radii)
  let xf : @locus.Transform2D = @locus.Transform2D::translate(5.0, -3.0)
  let color : @locus.Color = @locus.Color::from_rgba8(32, 128, 240, 255)
  let arena : @locus.GenArena[String] = @locus.GenArena::new()
  let id : @locus.SceneNodeId = arena.alloc("node-a")
  assert_true(id.is_valid())
  assert_eq(arena.get(id), Some("node-a"))
  assert_eq(arena.active_count(), 1)
  assert_true(rrect.contains_point(@locus.Vec2::new(60.0, 40.0)))
  assert_eq(
    xf.transform_point(@locus.Vec2::new(1.0, 2.0)),
    @locus.Vec2::new(6.0, -1.0),
  )
  assert_true(color.is_opaque())
  let _ = arena.remove(id)
  assert_true(arena.is_empty())
}

///|
test "facade: all primitive re-exports" {
  // Cover all 27 @primitive types & enums through @locus only.
  let stop0 : @locus.GradientStop = @locus.GradientStop::new(
    0.0,
    @locus.Color::from_rgb(1.0, 0.0, 0.0),
  )
  let stop1 : @locus.GradientStop = @locus.GradientStop::new(
    1.0,
    @locus.Color::from_rgb(0.0, 0.0, 1.0),
  )
  let lin : @locus.LinearGradient = @locus.LinearGradient::new(
    @locus.Vec2::zero(),
    @locus.Vec2::new(100.0, 0.0),
    [stop0, stop1],
  )
  let rad : @locus.RadialGradient = @locus.RadialGradient::new(
    @locus.Vec2::new(50.0, 50.0),
    40.0,
    [stop0, stop1],
  )
  let p_lin : @locus.Paint = @locus.Paint::LinearGradient(lin)
  let p_rad : @locus.Paint = @locus.Paint::RadialGradient(rad)
  assert_true(p_lin.is_visible())
  assert_true(p_rad.is_visible())

  let cap : @locus.StrokeCap = @locus.StrokeCap::Round
  let join : @locus.StrokeJoin = @locus.StrokeJoin::Bevel
  let align : @locus.StrokeAlignment = @locus.StrokeAlignment::Outside
  let stroke : @locus.StrokeStyle = @locus.StrokeStyle::new(
    2.0,
    @locus.Paint::solid(@locus.Color::black()),
    cap~,
    join~,
    alignment=align,
  )
  let shadow : @locus.BoxShadow = @locus.BoxShadow::new(
    @locus.Vec2::new(0.0, 4.0),
    12.0,
    2.0,
    @locus.Color::from_rgba(0.0, 0.0, 0.0, 0.3),
  )
  let box_vis : @locus.BoxVisual = @locus.BoxVisual::new(
    fill=p_lin,
    radii=@locus.CornerRadii::uniform(6.0),
    stroke=Some(stroke),
    shadows=[shadow],
  )

  let rule : @locus.FillRule = @locus.FillRule::EvenOdd
  let builder : @locus.VectorPathBuilder = @locus.VectorPathBuilder::new(
    fill_rule=rule,
  )
  builder.move_to(@locus.Vec2::new(0.0, 0.0))
  builder.line_to(@locus.Vec2::new(20.0, 0.0))
  builder.quad_to(@locus.Vec2::new(20.0, 20.0), @locus.Vec2::new(0.0, 20.0))
  builder.close()
  let path : @locus.VectorPath = builder.build()
  let cmds : Array[@locus.PathCommand] = path.commands()
  assert_true(cmds.length() >= 4)
  let flattened : Array[@locus.FlattenedSubpath] = path.flatten()
  assert_eq(flattened.length(), 1)
  assert_true(flattened[0].is_closed())
  let path_vis : @locus.PathVisual = @locus.PathVisual::new(
    path,
    fill=p_rad,
    stroke=Some(stroke),
  )

  let shaped : @locus.ShapedTextId = @locus.ShapedTextId::from_raw(7)
  assert_true(shaped.is_valid())
  let deco : @locus.TextDecoration = @locus.TextDecoration::Underline
  let text_vis : @locus.TextRunVisual = @locus.TextRunVisual::new(
    @locus.Color::white(),
    decoration=deco,
  )

  let img_id : @locus.ImageId = @locus.ImageId::from_raw(3)
  let img_fit : @locus.ImageFit = @locus.ImageFit::Cover
  let img_vis : @locus.ImageVisual = @locus.ImageVisual::new(
    img_id,
    fit=img_fit,
  )

  let blend : @locus.BlendMode = @locus.BlendMode::Multiply
  let clip : @locus.ClipShape = @locus.ClipShape::rounded_rect(
    @locus.RoundedRect::uniform(@locus.Rect::new(0.0, 0.0, 80.0, 40.0), 4.0),
  )
  let pe : @locus.PointerEvents = @locus.PointerEvents::Auto
  let kind_box : @locus.VisualKind = @locus.VisualKind::Box(box_vis)
  let kind_path : @locus.VisualKind = @locus.VisualKind::Path(path_vis)
  let kind_text : @locus.VisualKind = @locus.VisualKind::TextRun(text_vis)
  let kind_img : @locus.VisualKind = @locus.VisualKind::Image(img_vis)

  let nv_box : @locus.NodeVisual = @locus.NodeVisual::new(
    kind_box,
    opacity=0.9,
    blend_mode=blend,
    clip~,
    pointer_events=pe,
  )
  let nv_path : @locus.NodeVisual = @locus.NodeVisual::new(kind_path)
  let nv_text : @locus.NodeVisual = @locus.NodeVisual::new(kind_text)
  let nv_img : @locus.NodeVisual = @locus.NodeVisual::new(kind_img)
  assert_eq(nv_box.blend_mode(), @locus.BlendMode::Multiply)
  assert_true(nv_path.pointer_events().tests_self())
  assert_false(nv_text.is_transparent())
  assert_false(nv_img.is_transparent())
}

///|
test "facade: spatial and scene re-exports" {
  // Cover all 3 @spatial types and 3 @scene types through @locus only.
  let cfg : @locus.DamageConfig = @locus.DamageConfig::default()
    .with_max_rects(8)
    .with_slack(4.0)
  let tracker : @locus.DamageTracker = @locus.DamageTracker::new(config=cfg)
  tracker.record_dirty_rect(@locus.Rect::new(10.0, 10.0, 20.0, 20.0))
  let flushed = tracker.flush()
  assert_eq(flushed.length(), 1)

  let index : @locus.SpatialIndex = @locus.SpatialIndex::new()
  let rt = @delta.Runtime::new()
  let scene : @locus.SceneGraph = @locus.scene_graph(rt, damage_config=cfg)
  let scope = rt.create_scope()
  let node = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::black()),
    ),
    rect=@locus.Rect::new(0.0, 0.0, 50.0, 30.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), node))
  assert_true(index.upsert(node, @locus.Rect::new(0.0, 0.0, 50.0, 30.0)))
  assert_true(index.validate_invariants())
  assert_eq(index.query_point(@locus.Vec2::new(10.0, 10.0)), [node])

  let update : @locus.LayoutUpdate = @locus.LayoutUpdate::for_node(
    node,
    @locus.Rect::new(12.0, 16.0, 80.0, 40.0),
    content_size=@locus.Size::new(80.0, 40.0),
    first_baseline=Some(24.0),
    shaped_text=@locus.ShapedTextId::from_raw(11),
  )
  assert_eq(scene.apply_layout_batch([update]), 1)
  assert_eq(scene.rect(node), Some(@locus.Rect::new(12.0, 16.0, 80.0, 40.0)))
  assert_eq(scene.shaped_text(node), Some(@locus.ShapedTextId::from_raw(11)))

  scope.dispose()
  let retired = scene.drain_retired_shaped_texts()
  assert_eq(retired, [@locus.ShapedTextId::from_raw(11)])
  scene.dispose()
  let diag : @locus.RetainedDiagnostics = scene.diagnostics()
  assert_true(diag.is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "facade: input re-exports (all 13 types and 6 hit_test functions)" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router : @locus.PointerRouter = @locus.pointer_router(rt)
  let scope = rt.create_scope()

  let card = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb(0.2, 0.4, 0.8)),
    ),
    rect=@locus.Rect::new(20.0, 30.0, 120.0, 60.0),
    scope~,
  )
  let btn = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb(0.9, 0.2, 0.2)),
    ),
    rect=@locus.Rect::new(10.0, 10.0, 40.0, 24.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), card))
  assert_true(scene.append_child(card, btn))
  let _ = scene.flush_frame()

  let opts : @locus.HitTestOptions = @locus.HitTestOptions::spatial_pruned()
  let pt = @locus.Vec2::new(40.0, 48.0)
  let h1 : @locus.HitTestResult? = @locus.hit_test(scene, pt, options=opts)
  let h2 : @locus.HitTestResult? = @locus.hit_test_xy(
    scene,
    40.0,
    48.0,
    options=opts,
  )
  let all1 : Array[@locus.HitTestResult] = @locus.hit_test_all(
    scene,
    pt,
    options=opts,
  )
  let all2 : Array[@locus.HitTestResult] = @locus.hit_test_xy_all(
    scene,
    40.0,
    48.0,
    options=opts,
  )
  let (hs1, visited1) = @locus.hit_test_with_stats(scene, pt, options=opts)
  let (hs2, visited2) = @locus.hit_test_xy_with_stats(
    scene,
    40.0,
    48.0,
    options=opts,
  )

  assert_eq(h1.map(fn(r) { r.target() }), Some(btn))
  assert_eq(h2.map(fn(r) { r.target() }), Some(btn))
  assert_eq(hs1.map(fn(r) { r.target() }), Some(btn))
  assert_eq(hs2.map(fn(r) { r.target() }), Some(btn))
  assert_true(visited1 > 0 && visited2 > 0)
  assert_eq(all1.length(), 2)
  assert_eq(all2.length(), 2)
  let entries : Array[@locus.HitTestEntry] = h1.unwrap().path()
  assert_true(entries.length() >= 2)

  let log : Array[(@locus.PointerEventKind, @locus.SceneNodeId)] = []
  let h_btn : @locus.ListenerHandle = router.on(
    btn,
    @locus.PointerEventKind::Down,
    fn(ctx : @locus.PointerEventContext) {
      let ev : @locus.PointerEvent = ctx.event()
      log.push((ev.kind(), ev.current_target()))
      ctx.stop_propagation()
    },
    scope~,
  )
  let h_card : @locus.ListenerHandle = router.on(
    card,
    @locus.PointerEventKind::Down,
    fn(ctx : @locus.PointerEventContext) {
      log.push((ctx.event().kind(), ctx.event().current_target()))
    },
    scope~,
  )
  assert_true(h_btn.is_valid())
  assert_true(h_card.is_valid())

  let mods : @locus.KeyModifiers = @locus.KeyModifiers::new(shift=true)
  let down_input : @locus.PointerInput = @locus.PointerInput::down(
    pt,
    pointer_id=1,
    button=@locus.MouseButton::Left,
    modifiers=mods,
    click_count=1,
  )
  let res : @locus.DispatchResult = router.dispatch(
    scene,
    down_input,
    options=opts,
  )
  assert_eq(res.target(), Some(btn))
  assert_true(res.propagation_stopped())
  assert_eq(log, [(@locus.PointerEventKind::Down, btn)])

  scope.dispose()
  router.dispose()
  scene.dispose()
  let rdiag : @locus.RouterDiagnostics = router.diagnostics()
  assert_true(rdiag.is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "facade: display_list re-exports, wire constants, and render_frame pipelines" {
  // Verify all 6 WIRE_* constants through @locus.
  assert_eq(@locus.WIRE_ALIGNMENT, 8)
  assert_eq(@locus.WIRE_FLAG_PIXEL_SNAPPED, 1)
  assert_eq(@locus.WIRE_HEADER_BYTES, 24)
  assert_eq(@locus.WIRE_MAGIC, 0x5344434CU)
  assert_eq(@locus.WIRE_RECT_BYTES, 32)
  assert_eq(@locus.WIRE_VERSION, 1)

  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let scope = rt.create_scope()

  let panel = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(
        @locus.Color::from_rgb8(24, 96, 192),
        radii=@locus.CornerRadii::uniform(6.0),
      ),
    ),
    rect=@locus.Rect::new(10.0, 20.0, 120.0, 60.0),
    scope~,
  )
  let offscreen = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::black()),
    ),
    rect=@locus.Rect::new(500.0, 500.0, 40.0, 40.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), panel))
  assert_true(scene.append_child(scene.root(), offscreen))

  // 1) render_frame_with_stats (dirty frame with pixel snap config)
  let viewport = @locus.Rect::new(0.0, 0.0, 800.0, 600.0)
  let cfg : @locus.DisplayListConfig = @locus.DisplayListConfig::with_pixel_snap(
    2.0,
  )
  let (frame1, stats1) : (@locus.DisplayFrame, @locus.BuildStats) = @locus.render_frame_with_stats(
    scene,
    viewport~,
    config=cfg,
  )
  assert_false(frame1.is_empty())
  assert_true(frame1.is_pixel_snapped())
  assert_true(frame1.is_stack_balanced())
  assert_true(stats1.visited_nodes() > 0)
  assert_eq(@locus.validate_stack_balance(frame1.ops()), Ok(()))

  // Verify RenderOp pattern matching & direct build_display_list / encode_frame / decode_frame.
  let mut saw_rrect_fill = false
  for op in frame1.ops() {
    match op {
      @locus.RenderOp::DrawRoundedRectFill(_, _) => saw_rrect_fill = true
      _ => ()
    }
  }
  assert_true(saw_rrect_fill)

  let one_shot_bytes = @locus.encode_frame(frame1)
  assert_eq(@locus.decode_frame(one_shot_bytes), Ok(frame1))
  let manual_frame = @locus.build_display_list(
    scene,
    frame1.damage_rects(),
    config=cfg,
  )
  assert_eq(manual_frame, frame1)
  let (manual_frame2, _stats2) = @locus.build_display_list_with_stats(
    scene,
    frame1.damage_rects(),
    config=cfg,
  )
  assert_eq(manual_frame2, frame1)

  // Verify StackBalanceError, StackKind, WireError types through @locus.
  let bad_ops : Array[@locus.RenderOp] = [@locus.RenderOp::pop_clip()]
  match @locus.validate_stack_balance(bad_ops) {
    Err(@locus.StackBalanceError::Underflow(found=@locus.StackKind::Clip, ..)) =>
      ()
    _ => fail("expected StackBalanceError::Underflow(Clip)")
  }
  let truncated_res : Result[@locus.DisplayFrame, @locus.WireError] = @locus.decode_frame(
    Bytes::from_array([b'\x00']),
  )
  assert_eq(truncated_res, Err(@locus.WireError::TruncatedHeader))

  // 2) Dirty frame followed by static 0-op frame reusing the same WireEncoder (L-03).
  assert_true(scene.set_rect(panel, @locus.Rect::new(16.0, 24.0, 120.0, 60.0)))
  let enc : @locus.WireEncoder = @locus.wire_encoder(capacity=256)
  let dirty_bytes = @locus.render_frame_wire(
    scene,
    viewport~,
    config=cfg,
    encoder=enc,
  )
  let dirty_len = enc.last_byte_length()
  assert_eq(dirty_len, dirty_bytes.length())
  assert_true(dirty_len > @locus.WIRE_HEADER_BYTES)
  assert_eq(dirty_len % @locus.WIRE_ALIGNMENT, 0)

  match @locus.inspect_wire_layout(dirty_bytes) {
    Ok((hdr, spans)) => {
      let header : @locus.WireHeader = hdr
      let records : Array[@locus.WireRecordSpan] = spans
      assert_eq(header.magic(), @locus.WIRE_MAGIC)
      assert_eq(header.version(), @locus.WIRE_VERSION)
      assert_true(header.is_pixel_snapped())
      assert_true(records.length() > 0)
      for span in records {
        assert_true(span.is_aligned())
        assert_eq(span.byte_offset() % @locus.WIRE_ALIGNMENT, 0)
      }
    }
    Err(_) => fail("inspect_wire_layout failed on dirty frame")
  }
  match @locus.decode_frame(dirty_bytes) {
    Ok(decoded_dirty) => {
      assert_false(decoded_dirty.is_empty())
      assert_true(decoded_dirty.is_stack_balanced())
    }
    Err(_) => fail("decode_frame failed on dirty frame")
  }

  // Next frame has no mutations: static frame must produce 0 ops and shrink encoder length.
  let static_bytes = @locus.render_frame_wire(
    scene,
    viewport~,
    config=cfg,
    encoder=enc,
  )
  let static_len = enc.last_byte_length()
  assert_eq(static_len, static_bytes.length())
  assert_eq(static_len, @locus.WIRE_HEADER_BYTES)
  assert_true(static_len < dirty_len)
  assert_eq(static_len % @locus.WIRE_ALIGNMENT, 0)
  match @locus.inspect_wire_layout(static_bytes) {
    Ok((hdr, spans)) => {
      assert_eq(hdr.damage_count(), 0)
      assert_eq(hdr.command_count(), 0)
      assert_eq(spans.length(), 0)
    }
    Err(_) => fail("inspect_wire_layout failed on static frame")
  }
  assert_eq(@locus.decode_frame(static_bytes), Ok(@locus.DisplayFrame::empty()))

  // 3) One-shot render_frame and render_frame_wire (without encoder) on static scene.
  let empty_frame = @locus.render_frame(scene, viewport~)
  assert_true(empty_frame.is_empty())
  let oneshot_static = @locus.render_frame_wire(scene, viewport~)
  assert_eq(oneshot_static.length(), @locus.WIRE_HEADER_BYTES)
  assert_eq(
    @locus.decode_frame(oneshot_static),
    Ok(@locus.DisplayFrame::empty()),
  )

  scope.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "facade: render_frame_wire_view, encode_view, decode_frame_view, and validate_frame_view" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let scope = rt.create_scope()
  let viewport = @locus.Rect::new(0.0, 0.0, 640.0, 480.0)

  let card = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(
        @locus.Color::from_rgb8(56, 189, 248),
        radii=@locus.CornerRadii::uniform(8.0),
      ),
    ),
    rect=@locus.Rect::new(20.0, 30.0, 140.0, 56.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), card))

  let enc = @locus.wire_encoder(capacity=0)
  let view1 = @locus.render_frame_wire_view(scene, viewport~, encoder=enc)
  assert_eq(view1.length(), enc.last_byte_length())
  assert_true(view1.length() > @locus.WIRE_HEADER_BYTES)
  assert_eq(view1.length() % @locus.WIRE_ALIGNMENT, 0)

  // Wrap view1 bytes inside a non-zero offset parent envelope and verify decode_frame_view + validate_frame_view.
  let env_arr : Array[Byte] = [b'\xDE', b'\xAD', b'\xBE', b'\xEF', b'\x01']
  for i = 0; i < view1.length(); i = i + 1 {
    env_arr.push(view1[i])
  }
  env_arr.push(b'\xFF')
  let envelope = Bytes::from_array(env_arr)
  let sub = envelope[5:5 + view1.length()]
  match (@locus.decode_frame_view(sub), @locus.validate_frame_view(sub)) {
    (Ok(decoded), Ok(op_count)) => {
      assert_eq(decoded.op_count(), op_count)
      assert_true(op_count > 0)
      assert_true(decoded.is_stack_balanced())
      // Encoding the decoded frame via encode_view matches byte-for-byte.
      let reencoded = enc.encode_view(decoded)
      assert_eq(Bytes::from_array(reencoded)[:], sub)
    }
    _ => fail("expected valid non-zero offset wire slice decode and validate")
  }

  // Static frame through reusable encoder produces header-only view (0 ops).
  let static_view = @locus.render_frame_wire_view(scene, viewport~, encoder=enc)
  assert_eq(static_view.length(), @locus.WIRE_HEADER_BYTES)
  assert_eq(enc.last_byte_length(), @locus.WIRE_HEADER_BYTES)
  let static_bytes = Bytes::from_array(static_view)
  assert_eq(@locus.validate_frame_view(static_bytes[:]), Ok(0))
  assert_eq(
    @locus.decode_frame_view(static_bytes[:]),
    Ok(@locus.DisplayFrame::empty()),
  )

  // One-shot render_frame_wire_view without explicit encoder also works cleanly.
  let oneshot_view = @locus.render_frame_wire_view(scene, viewport~)
  assert_eq(oneshot_view.length(), @locus.WIRE_HEADER_BYTES)
  assert_eq(
    @locus.validate_frame_view(Bytes::from_array(oneshot_view)[:]),
    Ok(0),
  )

  scope.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
