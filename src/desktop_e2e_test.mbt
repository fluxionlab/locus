///|
fn rect_covered_by_any(
  target : @locus.Rect,
  rects : Array[@locus.Rect],
) -> Bool {
  if target.is_empty() {
    return true
  }
  for r in rects {
    if r.contains_rect(target) {
      return true
    }
  }
  false
}

///|
fn assert_approx(
  actual : Double,
  expected : Double,
  eps : Double,
) -> Unit raise {
  let diff = (actual - expected).abs()
  assert_true(diff <= eps)
}

///|
test "desktop e2e: 120Hz VSync QueueScheduler, Computed material, RxList Splice/Reorder, ABA layout & ShapedTextId, IME, 4K dual micro-damage, and 8B Wire round-trip" {
  let rt = @delta.Runtime::new()
  let vsync = @delta.QueueScheduler::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let root_scope = rt.create_scope()
  let viewport_4k = @locus.Rect::new(0.0, 0.0, 3840.0, 2160.0)

  // Reactive UI state owned by root_scope.
  let hovered = root_scope.with_scope(() => @delta.atom(rt, false))
  let active = root_scope.with_scope(() => @delta.atom(rt, false))
  let scroll_pos = root_scope.with_scope(() => {
    @delta.atom(rt, @locus.Vec2::new(40.0, 135.0))
  })
  let color_idle = @locus.Color::from_rgb8(46, 52, 64)
  let color_hover = @locus.Color::from_rgb8(94, 129, 172)
  let color_active = @locus.Color::from_rgb8(136, 192, 208)

  let btn_visual = root_scope.with_scope(() => {
    @delta.computed(rt, () => {
      let fill_color = if active.get() {
        color_active
      } else if hovered.get() {
        color_hover
      } else {
        color_idle
      }
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(
          fill_color,
          radii=@locus.CornerRadii::uniform(6.0),
        ),
      )
    })
  })

  // 1) Top-left blinking caret (10, 10, 2, 18) and bottom-right status dot (3800, 2130, 16, 16).
  let caret_color_a = @locus.Color::from_rgb8(236, 239, 244)
  let caret_color_b = @locus.Color::from_rgb8(208, 135, 112)
  let status_color_a = @locus.Color::from_rgb8(163, 190, 140)
  let status_color_b = @locus.Color::from_rgb8(191, 97, 106)

  let caret = scene.create_node(
    visual=@locus.NodeVisual::from_box(@locus.BoxVisual::solid(caret_color_a)),
    rect=@locus.Rect::new(10.0, 10.0, 2.0, 18.0),
    scope=root_scope,
  )
  let status_dot = scene.create_node(
    visual=@locus.NodeVisual::from_box(@locus.BoxVisual::solid(status_color_a)),
    rect=@locus.Rect::new(3800.0, 2130.0, 16.0, 16.0),
    scope=root_scope,
  )
  assert_true(scene.append_child(scene.root(), caret))
  assert_true(scene.append_child(scene.root(), status_dot))

  // 2) Scrollable editor container with clip and separate W_self / W_children.
  let scroll_container = scene.create_node(
    visual=@locus.NodeVisual::container(
      clip=@locus.ClipShape::rect(@locus.Rect::new(0.0, 0.0, 600.0, 400.0)),
    ),
    rect=@locus.Rect::new(200.0, 120.0, 600.0, 400.0),
    scope=root_scope,
  )
  assert_true(
    scene.bind_scroll_offset(
      scroll_container,
      () => scroll_pos.get(),
      scheduler=vsync,
      scope=root_scope,
    ),
  )
  let editor_text = scene.create_node(
    visual=@locus.NodeVisual::from_text_run(
      @locus.TextRunVisual::new(@locus.Color::white()),
    ),
    rect=@locus.Rect::new(24.0, 180.0, 300.0, 28.0),
    scope=root_scope,
  )
  assert_true(
    scene.set_shaped_text(editor_text, @locus.ShapedTextId::from_raw(100)),
  )
  assert_true(scene.append_child(scene.root(), scroll_container))
  assert_true(scene.append_child(scroll_container, editor_text))

  // 3) Reactive Computed button bound via VSync QueueScheduler.
  let action_btn = scene.create_node(
    rect=@locus.Rect::new(1400.0, 200.0, 160.0, 48.0),
    scope=root_scope,
  )
  assert_true(
    scene.bind_visual(
      action_btn,
      () => btn_visual.get(),
      scheduler=vsync,
      scope=root_scope,
    ),
  )
  assert_true(scene.append_child(scene.root(), action_btn))

  // 4) Sidebar children driven by RxList (Splice + Reorder) through QueueScheduler.
  let sidebar = scene.create_node(
    visual=@locus.NodeVisual::container(),
    rect=@locus.Rect::new(900.0, 120.0, 320.0, 800.0),
    scope=root_scope,
  )
  assert_true(scene.append_child(scene.root(), sidebar))
  let make_row = fn(y : Double, rgb : Int32) -> @locus.SceneNodeId {
    scene.create_node(
      visual=@locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(@locus.Color::from_rgb8(rgb, 80, 120)),
      ),
      rect=@locus.Rect::new(0.0, y, 320.0, 40.0),
      scope=root_scope,
    )
  }
  let row0 = make_row(0.0, 40)
  let row1 = make_row(48.0, 60)
  let row2 = make_row(96.0, 80)
  let row3 = make_row(144.0, 100)
  let row4 = make_row(192.0, 120)
  let rx_rows = root_scope.with_scope(() => {
    @delta.rx_list(rt, [row0, row1, row2])
  })
  assert_true(
    scene.bind_children_list(
      sidebar,
      rx_rows,
      scheduler=vsync,
      scope=root_scope,
    ),
  )
  assert_eq(scene.children(sidebar), [row0, row1, row2])

  // 5) 12 untouched middle-screen cards to verify dirty-rect subtree culling.
  for i = 0; i < 12; i = i + 1 {
    let col = (i % 4).to_double()
    let row = (i / 4).to_double()
    let card = scene.create_node(
      visual=@locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(
          @locus.Color::from_rgb8(59, 66, 82),
          radii=@locus.CornerRadii::uniform(8.0),
        ),
      ),
      rect=@locus.Rect::new(
        1800.0 + col * 320.0,
        400.0 + row * 280.0,
        280.0,
        220.0,
      ),
      scope=root_scope,
    )
    assert_true(scene.append_child(scene.root(), card))
  }

  // Initial VSync baseline frame.
  vsync.flush()
  let (init_frame, init_stats) = @locus.render_frame_with_stats(
    scene,
    viewport=viewport_4k,
  )
  assert_false(init_frame.is_empty())
  assert_true(init_frame.is_stack_balanced())
  assert_true(init_stats.visited_nodes() >= 18)
  assert_false(scene.is_dirty())

  // Phase A: QueueScheduler defers Computed material propagation until VSync flush.
  hovered.set(true)
  assert_true(vsync.pending_count() > 0)
  assert_eq(
    scene.visual(action_btn),
    Some(
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(
          color_idle,
          radii=@locus.CornerRadii::uniform(6.0),
        ),
      ),
    ),
  )
  vsync.flush()
  assert_eq(vsync.pending_count(), 0)
  assert_eq(
    scene.visual(action_btn),
    Some(
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(
          color_hover,
          radii=@locus.CornerRadii::uniform(6.0),
        ),
      ),
    ),
  )

  @delta.batch(rt, () => {
    hovered.set(true)
    active.set(true)
  })
  assert_true(vsync.pending_count() > 0)
  vsync.flush()
  assert_eq(
    scene.visual(action_btn),
    Some(
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(
          color_active,
          radii=@locus.CornerRadii::uniform(6.0),
        ),
      ),
    ),
  )

  // Phase B: RxList Splice + Reorder deferred by QueueScheduler.
  let removed_rows = rx_rows.splice(1, 1, inserted=[row3, row4])
  assert_eq(removed_rows, [row1])
  assert_true(vsync.pending_count() > 0)
  assert_eq(scene.children(sidebar), [row0, row1, row2])
  vsync.flush()
  assert_eq(scene.children(sidebar), [row0, row3, row4, row2])

  // Permute [row0, row3, row4, row2] -> [row2, row0, row3, row4].
  rx_rows.reorder([(0, 1), (1, 2), (2, 3), (3, 0)])
  assert_true(vsync.pending_count() > 0)
  vsync.flush()
  assert_eq(scene.children(sidebar), [row2, row0, row3, row4])

  // Phase C: @layout 64-bit user_tag incremental batch + same-frame ABA slot reuse + ShapedTextId retirement.
  let ephemeral = scene.create_node(
    visual=@locus.NodeVisual::from_text_run(
      @locus.TextRunVisual::new(@locus.Color::white()),
    ),
    rect=@locus.Rect::new(1400.0, 420.0, 180.0, 24.0),
    scope=root_scope,
  )
  assert_true(scene.append_child(scene.root(), ephemeral))
  assert_true(
    scene.set_shaped_text(ephemeral, @locus.ShapedTextId::from_raw(201)),
  )
  let stale_tag = ephemeral.to_u64()
  let old_slot_index = ephemeral.index()
  let old_slot_gen = ephemeral.gen()

  // Destroy ephemeral and immediately allocate reused in the same frame -> ABA slot reuse.
  assert_true(scene.remove_node(ephemeral))
  let reused = scene.create_node(
    visual=@locus.NodeVisual::from_text_run(
      @locus.TextRunVisual::new(@locus.Color::white()),
    ),
    rect=@locus.Rect::new(1400.0, 460.0, 180.0, 24.0),
    scope=root_scope,
  )
  assert_eq(reused.index(), old_slot_index)
  assert_true(reused.gen() != old_slot_gen)
  assert_true(scene.append_child(scene.root(), reused))
  assert_true(scene.set_shaped_text(reused, @locus.ShapedTextId::from_raw(202)))

  let applied = scene.apply_layout_batch([
    @locus.LayoutUpdate::for_user_tag(
      stale_tag,
      @locus.Rect::new(999.0, 999.0, 50.0, 50.0),
      shaped_text=@locus.ShapedTextId::from_raw(999),
    ),
    @locus.LayoutUpdate::for_user_tag(
      reused.to_u64(),
      @locus.Rect::new(1400.0, 500.0, 210.0, 32.0),
      content_size=@locus.Size::new(210.0, 32.0),
      first_baseline=Some(24.0),
      shaped_text=@locus.ShapedTextId::from_raw(203),
    ),
    @locus.LayoutUpdate::for_user_tag(
      editor_text.to_u64(),
      @locus.Rect::new(24.0, 180.0, 320.0, 28.0),
      content_size=@locus.Size::new(320.0, 28.0),
      first_baseline=Some(20.0),
      shaped_text=@locus.ShapedTextId::from_raw(101),
    ),
  ])
  assert_eq(applied, 2)
  assert_false(
    scene.apply_layout_by_user_tag(
      stale_tag,
      @locus.Rect::new(1.0, 2.0, 3.0, 4.0),
    ),
  )
  assert_eq(
    scene.rect(reused),
    Some(@locus.Rect::new(1400.0, 500.0, 210.0, 32.0)),
  )
  assert_eq(scene.first_baseline(reused), Some(24.0))
  assert_eq(scene.shaped_text(reused), Some(@locus.ShapedTextId::from_raw(203)))
  assert_eq(
    scene.shaped_text(editor_text),
    Some(@locus.ShapedTextId::from_raw(101)),
  )

  let retired = scene.drain_retired_shaped_texts()
  assert_eq(retired, [
    @locus.ShapedTextId::from_raw(201),
    @locus.ShapedTextId::from_raw(202),
    @locus.ShapedTextId::from_raw(100),
  ])
  assert_eq(scene.retired_shaped_text_count(), 0)

  // Phase D: Scroll W_self / W_children separation & Desktop IME local_to_world_rect query.
  let _ = scene.flush_frame(viewport=viewport_4k)
  assert_eq(
    scene.world_self_transform(scroll_container),
    Some(@locus.Transform2D::translate(200.0, 120.0)),
  )
  assert_eq(
    scene.world_children_transform(scroll_container),
    Some(@locus.Transform2D::translate(160.0, -15.0)),
  )
  let ime_local = @locus.Rect::new(52.0, 4.0, 2.0, 18.0)
  assert_eq(
    scene.local_to_world_rect(editor_text, ime_local),
    Some(@locus.Rect::new(236.0, 169.0, 2.0, 18.0)),
  )

  // Scroll vertically by +50 px -> IME shifts up by 50 px while container W_self stays fixed.
  scroll_pos.set(@locus.Vec2::new(40.0, 185.0))
  vsync.flush()
  let _ = scene.flush_frame(viewport=viewport_4k)
  assert_eq(
    scene.world_self_transform(scroll_container),
    Some(@locus.Transform2D::translate(200.0, 120.0)),
  )
  assert_eq(
    scene.local_to_world_rect(editor_text, ime_local),
    Some(@locus.Rect::new(236.0, 119.0, 2.0, 18.0)),
  )

  // Phase E: 4K dual micro-damage non-degeneration + subtree culling + 8B Wire round-trip + static 0-op frame.
  assert_false(scene.is_dirty())
  assert_true(
    scene.set_visual(
      caret,
      @locus.NodeVisual::from_box(@locus.BoxVisual::solid(caret_color_b)),
    ),
  )
  assert_true(
    scene.set_visual(
      status_dot,
      @locus.NodeVisual::from_box(@locus.BoxVisual::solid(status_color_b)),
    ),
  )

  let (micro_frame, micro_stats) = @locus.render_frame_with_stats(
    scene,
    viewport=viewport_4k,
  )
  assert_eq(micro_frame.damage_rect_count(), 2)
  let dmg = micro_frame.damage_rects()
  let total_damage_area = dmg[0].area() + dmg[1].area()
  assert_true(total_damage_area > 0.0 && total_damage_area < 1000.0)
  assert_true(rect_covered_by_any(@locus.Rect::new(10.0, 10.0, 2.0, 18.0), dmg))
  assert_true(
    rect_covered_by_any(@locus.Rect::new(3800.0, 2130.0, 16.0, 16.0), dmg),
  )
  assert_true(micro_stats.culled_subtrees() >= 12)
  assert_true(micro_frame.is_stack_balanced())
  assert_true(micro_frame.op_count() > 0)

  let enc = @locus.wire_encoder(capacity=1024)
  let wire_bytes = enc.encode(micro_frame)
  assert_eq(enc.last_byte_length(), wire_bytes.length())
  assert_eq(wire_bytes.length() % @locus.WIRE_ALIGNMENT, 0)

  match @locus.inspect_wire_layout(wire_bytes) {
    Ok((hdr, spans)) => {
      assert_eq(hdr.magic(), @locus.WIRE_MAGIC)
      assert_eq(hdr.version(), @locus.WIRE_VERSION)
      assert_eq(hdr.damage_count(), 2)
      assert_eq(hdr.command_count(), micro_frame.op_count())
      assert_eq(hdr.byte_length(), wire_bytes.length())
      assert_eq(spans.length(), micro_frame.op_count())
      for span in spans {
        assert_true(span.is_aligned())
        assert_eq(span.byte_offset() % @locus.WIRE_ALIGNMENT, 0)
        assert_eq(span.record_bytes() % @locus.WIRE_ALIGNMENT, 0)
      }
    }
    Err(_) => fail("inspect_wire_layout failed on 4K micro-damage frame")
  }
  assert_eq(@locus.decode_frame(wire_bytes), Ok(micro_frame))

  // Subsequent static frame with no mutations must emit 0 ops and header-only wire packet.
  let static_bytes = @locus.render_frame_wire(
    scene,
    viewport=viewport_4k,
    encoder=enc,
  )
  assert_eq(static_bytes.length(), @locus.WIRE_HEADER_BYTES)
  assert_eq(enc.last_byte_length(), @locus.WIRE_HEADER_BYTES)
  assert_eq(@locus.decode_frame(static_bytes), Ok(@locus.DisplayFrame::empty()))
  assert_true(scene.validate_spatial_invariants())

  // Teardown and strict triple diagnostics clean check.
  root_scope.dispose()
  let final_retired = scene.drain_retired_shaped_texts()
  assert_eq(final_retired.length(), 2)
  assert_eq(scene.retired_shaped_text_count(), 0)
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "desktop e2e: PointerRouter drag capture across clip boundary, LCA Hover Enter/Leave, and stop_propagation bubbling" {
  let rt = @delta.Runtime::new()
  let vsync = @delta.QueueScheduler::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let scope = rt.create_scope()

  let panel = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(30, 34, 42)),
      clip=@locus.ClipShape::rect(@locus.Rect::new(0.0, 0.0, 420.0, 260.0)),
    ),
    rect=@locus.Rect::new(100.0, 100.0, 420.0, 260.0),
    scope~,
  )
  let card_a = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(46, 52, 64)),
    ),
    rect=@locus.Rect::new(20.0, 20.0, 180.0, 220.0),
    scope~,
  )
  let card_b = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(59, 66, 82)),
    ),
    rect=@locus.Rect::new(220.0, 20.0, 180.0, 220.0),
    scope~,
  )

  let btn_a_hovered = scope.with_scope(() => @delta.atom(rt, false))
  let btn_a_visual = scope.with_scope(() => {
    @delta.computed(rt, () => {
      let c = if btn_a_hovered.get() {
        @locus.Color::from_rgb8(136, 192, 208)
      } else {
        @locus.Color::from_rgb8(76, 86, 106)
      }
      @locus.NodeVisual::from_box(@locus.BoxVisual::solid(c))
    })
  })
  let btn_a = scene.create_node(
    rect=@locus.Rect::new(20.0, 20.0, 140.0, 50.0),
    scope~,
  )
  assert_true(
    scene.bind_visual(btn_a, () => btn_a_visual.get(), scheduler=vsync, scope~),
  )
  let drag_handle = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(235, 203, 139)),
    ),
    rect=@locus.Rect::new(20.0, 100.0, 140.0, 50.0),
    scope~,
  )
  let btn_b = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(163, 190, 140)),
    ),
    rect=@locus.Rect::new(20.0, 20.0, 140.0, 50.0),
    scope~,
  )

  assert_true(scene.append_child(scene.root(), panel))
  assert_true(scene.append_child(panel, card_a))
  assert_true(scene.append_child(panel, card_b))
  assert_true(scene.append_child(card_a, btn_a))
  assert_true(scene.append_child(card_a, drag_handle))
  assert_true(scene.append_child(card_b, btn_b))
  vsync.flush()
  let _ = scene.flush_frame()

  let hover_log : Array[(String, @locus.SceneNodeId, Bool)] = []
  let down_log : Array[@locus.SceneNodeId] = []
  let drag_log : Array[(String, Bool, Double, Double)] = []

  let register_hover = fn(node : @locus.SceneNodeId) {
    ignore(
      router.on(
        node,
        @locus.PointerEventKind::Enter,
        fn(ctx) {
          let ev = ctx.event()
          hover_log.push(("enter", ev.current_target(), ev.bubbles()))
          if ev.current_target() == btn_a {
            btn_a_hovered.set(true)
          }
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
          hover_log.push(("leave", ev.current_target(), ev.bubbles()))
          if ev.current_target() == btn_a {
            btn_a_hovered.set(false)
          }
        },
        scope~,
      ),
    )
  }
  register_hover(panel)
  register_hover(card_a)
  register_hover(btn_a)
  register_hover(drag_handle)
  register_hover(card_b)
  register_hover(btn_b)

  // Bubbling Down listeners with stop_propagation on btn_a.
  ignore(
    router.on(
      panel,
      @locus.PointerEventKind::Down,
      fn(ctx) { down_log.push(ctx.event().current_target()) },
      scope~,
    ),
  )
  ignore(
    router.on(
      card_a,
      @locus.PointerEventKind::Down,
      fn(ctx) { down_log.push(ctx.event().current_target()) },
      scope~,
    ),
  )
  ignore(
    router.on(
      btn_a,
      @locus.PointerEventKind::Down,
      fn(ctx) {
        down_log.push(ctx.event().current_target())
        ctx.stop_propagation()
      },
      scope~,
    ),
  )

  // Drag capture listeners on drag_handle.
  let mut capture_set_ok = false
  ignore(
    router.on(
      drag_handle,
      @locus.PointerEventKind::Down,
      fn(ctx) {
        let ev = ctx.event()
        capture_set_ok = router.set_pointer_capture(
          ev.pointer_id(),
          drag_handle,
        )
        drag_log.push(
          ("down", ev.is_captured(), ev.local_pos().x(), ev.local_pos().y()),
        )
        ctx.stop_propagation()
      },
      scope~,
    ),
  )
  ignore(
    router.on(
      drag_handle,
      @locus.PointerEventKind::Move,
      fn(ctx) {
        let ev = ctx.event()
        drag_log.push(
          ("move", ev.is_captured(), ev.local_pos().x(), ev.local_pos().y()),
        )
      },
      scope~,
    ),
  )
  ignore(
    router.on(
      drag_handle,
      @locus.PointerEventKind::Up,
      fn(ctx) {
        let ev = ctx.event()
        drag_log.push(
          ("up", ev.is_captured(), ev.local_pos().x(), ev.local_pos().y()),
        )
      },
      scope~,
    ),
  )

  // 1) Move onto btn_a (world: 100+20+20+10 = 150, 100+20+20+10 = 150).
  let _ = router.dispatch(
    scene,
    @locus.PointerInput::move_to(@locus.Vec2::new(150.0, 150.0), pointer_id=1),
  )
  assert_eq(hover_log, [
    ("enter", panel, false),
    ("enter", card_a, false),
    ("enter", btn_a, false),
  ])
  vsync.flush()
  assert_eq(
    scene.visual(btn_a),
    Some(
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(@locus.Color::from_rgb8(136, 192, 208)),
      ),
    ),
  )

  // 2) Down on btn_a -> stop_propagation prevents card_a and panel from receiving Down.
  let down_res = router.dispatch(
    scene,
    @locus.PointerInput::down(
      @locus.Vec2::new(150.0, 150.0),
      pointer_id=1,
      button=@locus.MouseButton::Left,
    ),
  )
  assert_eq(down_res.target(), Some(btn_a))
  assert_true(down_res.propagation_stopped())
  assert_eq(down_log, [btn_a])

  // 3) Move to btn_b (world: 100+220+20+10 = 350, 150) -> LCA is panel; panel must NOT leave/enter!
  hover_log.clear()
  let _ = router.dispatch(
    scene,
    @locus.PointerInput::move_to(@locus.Vec2::new(350.0, 150.0), pointer_id=1),
  )
  assert_eq(hover_log, [
    ("leave", btn_a, false),
    ("leave", card_a, false),
    ("enter", card_b, false),
    ("enter", btn_b, false),
  ])
  vsync.flush()
  assert_eq(
    scene.visual(btn_a),
    Some(
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(@locus.Color::from_rgb8(76, 86, 106)),
      ),
    ),
  )

  // 4) Down on drag_handle (world: 150, 100+20+100+10 = 230) acquires capture.
  hover_log.clear()
  let cap_down = router.dispatch(
    scene,
    @locus.PointerInput::down(
      @locus.Vec2::new(150.0, 230.0),
      pointer_id=1,
      button=@locus.MouseButton::Left,
    ),
  )
  assert_eq(cap_down.target(), Some(drag_handle))
  assert_true(capture_set_ok)
  assert_eq(router.captured_node(1), Some(drag_handle))

  // 5) Move far outside the clipped panel (world: 3200, 1900) -> still routed to drag_handle with is_captured=true.
  let drag_move = router.dispatch(
    scene,
    @locus.PointerInput::move_to(@locus.Vec2::new(3200.0, 1900.0), pointer_id=1),
  )
  assert_eq(drag_move.target(), Some(drag_handle))
  assert_eq(router.captured_node(1), Some(drag_handle))

  // 6) Up outside clipped panel -> delivered to drag_handle, auto-releases capture, and reconciles hover (leaves panel/card_a/drag_handle).
  hover_log.clear()
  let drag_up = router.dispatch(
    scene,
    @locus.PointerInput::up(
      @locus.Vec2::new(3200.0, 1900.0),
      pointer_id=1,
      button=@locus.MouseButton::Left,
    ),
  )
  assert_eq(drag_up.target(), Some(drag_handle))
  assert_eq(router.captured_node(1), None)
  assert_eq(router.hover_target(1), None)
  assert_eq(hover_log, [
    ("leave", drag_handle, false),
    ("leave", card_a, false),
    ("leave", panel, false),
  ])

  // Verify drag_handle received down -> captured move (local: 3200-140=3060, 1900-220=1680) -> captured up.
  assert_eq(drag_log.length(), 3)
  assert_eq(drag_log[0].0, "down")
  assert_eq(drag_log[1].0, "move")
  assert_true(drag_log[1].1)
  assert_approx(drag_log[1].2, 3060.0, 1.0e-9)
  assert_approx(drag_log[1].3, 1680.0, 1.0e-9)
  assert_eq(drag_log[2].0, "up")
  assert_true(drag_log[2].1)

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
