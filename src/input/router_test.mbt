///|
fn make_router_box_node(
  scene : @scene.SceneGraph,
  rect : @math.Rect,
  color? : @math.Color,
  radii? : @math.CornerRadii,
  clip? : @primitive.ClipShape,
  pointer_events? : @primitive.PointerEvents,
  local_transform? : @math.Transform2D,
  scroll_offset? : @math.Vec2,
  visible? : Bool,
  z_index? : Int32,
  scope? : @delta.OwnerScope,
) -> @math.SceneNodeId {
  let fill = match color {
    Some(c) => c
    None => @math.Color::from_rgb8(80, 120, 200)
  }
  let r = match radii {
    Some(cr) => cr
    None => @math.CornerRadii::zero()
  }
  let c = match clip {
    Some(cs) => cs
    None => @primitive.ClipShape::none()
  }
  let pe = match pointer_events {
    Some(p) => p
    None => @primitive.PointerEvents::Auto
  }
  let lt = match local_transform {
    Some(t) => t
    None => @math.Transform2D::identity()
  }
  let sc = match scroll_offset {
    Some(v) => v
    None => @math.Vec2::zero()
  }
  let vis = match visible {
    Some(v) => v
    None => true
  }
  let z = match z_index {
    Some(zi) => zi
    None => 0
  }
  scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(fill, radii=r),
      clip=c,
      pointer_events=pe,
    ),
    rect~,
    local_transform=lt,
    scroll_offset=sc,
    visible=vis,
    z_index=z,
    scope?,
  )
}

///|
test "REQ-04: event value model, sanitization, non-finite/negative canonicalization, and Enter/Leave input rejection" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)

  // KeyModifiers & MouseButton equality/accessors.
  let m_none = @input.KeyModifiers::none()
  assert_true(m_none.is_empty())
  let mods = @input.KeyModifiers::new(
    shift=true,
    ctrl=false,
    alt=true,
    meta=true,
  )
  assert_true(!mods.is_empty())
  assert_true(mods.shift())
  assert_true(!mods.ctrl())
  assert_true(mods.alt())
  assert_true(mods.meta())

  let buttons : Array[@input.MouseButton] = [
    None,
    Left,
    Right,
    Middle,
    Back,
    Forward,
  ]
  assert_eq(buttons.length(), 6)
  assert_true(buttons[1] != buttons[2])

  // PointerEventKind::bubbles() contract.
  assert_true(@input.PointerEventKind::Down.bubbles())
  assert_true(@input.PointerEventKind::Move.bubbles())
  assert_true(@input.PointerEventKind::Up.bubbles())
  assert_true(@input.PointerEventKind::Wheel.bubbles())
  assert_true(!@input.PointerEventKind::Cancel.bubbles())
  assert_true(!@input.PointerEventKind::Enter.bubbles())
  assert_true(!@input.PointerEventKind::Leave.bubbles())

  // Negative click_count clamped to 0; non-finite and -0.0 wheel deltas -> +0.0.
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let down_neg = @input.PointerInput::down(
    @math.Vec2::new(10.0, 20.0),
    pointer_id=7,
    button=Right,
    modifiers=mods,
    click_count=-5,
  )
  assert_eq(down_neg.pointer_id(), 7)
  assert_eq(down_neg.button(), Right)
  assert_eq(down_neg.modifiers(), mods)
  assert_eq(down_neg.click_count(), 0)

  let down_triple = @input.PointerInput::down(
    @math.Vec2::new(10.0, 20.0),
    click_count=3,
  )
  assert_eq(down_triple.click_count(), 3)

  let wheel_bad = @input.PointerInput::wheel(
    @math.Vec2::new(10.0, 20.0),
    nan,
    neg_inf,
  )
  assert_eq(wheel_bad.delta_x(), 0.0)
  assert_eq(wheel_bad.delta_y(), 0.0)
  assert_true(wheel_bad.delta_x().is_finite())
  assert_true(wheel_bad.delta_y().is_finite())

  let wheel_neg_zero = @input.PointerInput::wheel(
    @math.Vec2::new(10.0, 20.0),
    -0.0,
    pos_inf,
  )
  assert_eq(
    wheel_neg_zero,
    @input.PointerInput::wheel(@math.Vec2::new(10.0, 20.0), 0.0, 0.0),
  )
  // Verify canonical +0.0 sign bit (1.0 / +0.0 == +Infinity > 0).
  assert_true(1.0 / wheel_neg_zero.delta_x() > 0.0)

  // Direct Enter / Leave inputs are ignored with zero side effects.
  let box_node = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  assert_true(scene.append_child(scene.root(), box_node))
  let enter_res = router.dispatch(
    scene,
    @input.PointerInput::new(Enter, @math.Vec2::new(20.0, 20.0), pointer_id=1),
  )
  assert_eq(enter_res.events(), [])
  assert_eq(enter_res.target(), None)
  let leave_res = router.dispatch(
    scene,
    @input.PointerInput::new(Leave, @math.Vec2::new(20.0, 20.0), pointer_id=1),
  )
  assert_eq(leave_res.events(), [])
  assert_eq(router.diagnostics().active_pointers, 0)

  // ListenerHandle::none invariants.
  let h_none = @input.ListenerHandle::none()
  assert_true(h_none.is_none())
  assert_true(!h_none.is_valid())
  assert_true(!router.off(h_none))

  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-04 & REQ-06: multi-pointer isolation, first-touch Down/Wheel/Up hover sync, and LCA Enter/Leave ordering" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  // Tree: root -> panel -> (group_a -> btn_a, group_b -> btn_b)
  let panel = make_router_box_node(
    scene,
    @math.Rect::new(10.0, 10.0, 300.0, 200.0),
  )
  let group_a = make_router_box_node(
    scene,
    @math.Rect::new(10.0, 10.0, 120.0, 120.0),
  )
  let btn_a = make_router_box_node(
    scene,
    @math.Rect::new(10.0, 10.0, 80.0, 60.0),
  )
  let group_b = make_router_box_node(
    scene,
    @math.Rect::new(150.0, 10.0, 120.0, 120.0),
  )
  let btn_b = make_router_box_node(
    scene,
    @math.Rect::new(10.0, 10.0, 80.0, 60.0),
  )
  assert_true(scene.append_child(root, panel))
  assert_true(scene.append_child(panel, group_a))
  assert_true(scene.append_child(group_a, btn_a))
  assert_true(scene.append_child(panel, group_b))
  assert_true(scene.append_child(group_b, btn_b))

  let trace : Array[(Int32, @input.PointerEventKind, @math.SceneNodeId)] = []
  let target_mismatch = Ref(false)
  let nodes = [root, panel, group_a, btn_a, group_b, btn_b]
  for i = 0; i < nodes.length(); i = i + 1 {
    let n = nodes[i]
    ignore(
      router.on(n, Enter, ctx => {
        let ev = ctx.event()
        if ev.target() != ev.current_target() {
          target_mismatch.val = true
        }
        trace.push((ev.pointer_id(), Enter, ev.current_target()))
      }),
    )
    ignore(
      router.on(n, Leave, ctx => {
        let ev = ctx.event()
        if ev.target() != ev.current_target() {
          target_mismatch.val = true
        }
        trace.push((ev.pointer_id(), Leave, ev.current_target()))
      }),
    )
  }

  // Pointer 0 enters btn_a (world (40, 40) -> btn_a origin (30, 30), local (10, 10)).
  let r1 = router.dispatch(
    scene,
    @input.PointerInput::move_to(@math.Vec2::new(40.0, 40.0), pointer_id=0),
  )
  assert_eq(r1.target(), Some(btn_a))
  assert_eq(router.hover_path(0), [root, panel, group_a, btn_a])
  assert_eq(router.hover_target(0), Some(btn_a))
  assert_eq(trace, [
    (0, Enter, root),
    (0, Enter, panel),
    (0, Enter, group_a),
    (0, Enter, btn_a),
  ])

  // Verify local_pos accuracy on Enter events at every depth.
  assert_eq(r1.events()[0].local_pos(), @math.Vec2::new(40.0, 40.0)) // root
  assert_eq(r1.events()[1].local_pos(), @math.Vec2::new(30.0, 30.0)) // panel
  assert_eq(r1.events()[2].local_pos(), @math.Vec2::new(20.0, 20.0)) // group_a
  assert_eq(r1.events()[3].local_pos(), @math.Vec2::new(10.0, 10.0)) // btn_a

  // Move within btn_a produces zero Leave/Enter events.
  trace.clear()
  let r2 = router.dispatch(
    scene,
    @input.PointerInput::move_to(@math.Vec2::new(50.0, 50.0), pointer_id=0),
  )
  assert_eq(r2.target(), Some(btn_a))
  assert_eq(trace, [])

  // Pointer 1 (touch) directly sends Down on btn_b (world (180, 40)) without prior Move.
  // Pointer 0's hover path MUST remain untouched!
  let r_p1 = router.dispatch(
    scene,
    @input.PointerInput::down(
      @math.Vec2::new(180.0, 40.0),
      pointer_id=1,
      button=Left,
      click_count=2,
    ),
  )
  assert_eq(r_p1.target(), Some(btn_b))
  assert_eq(router.hover_path(1), [root, panel, group_b, btn_b])
  assert_eq(router.hover_path(0), [root, panel, group_a, btn_a])
  assert_eq(trace, [
    (1, Enter, root),
    (1, Enter, panel),
    (1, Enter, group_b),
    (1, Enter, btn_b),
  ])

  // Pointer 0 moves from btn_a -> btn_b: LCA is `panel`!
  // Expect Leave [btn_a, group_a] (bottom-up), then Enter [group_b, btn_b] (top-down).
  trace.clear()
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(190.0, 45.0), pointer_id=0),
    ),
  )
  assert_eq(trace, [
    (0, Leave, btn_a),
    (0, Leave, group_a),
    (0, Enter, group_b),
    (0, Enter, btn_b),
  ])
  assert_eq(router.hover_path(0), [root, panel, group_b, btn_b])

  // Pointer 2 directly sends Wheel on btn_a without prior Move.
  trace.clear()
  let wheel_res = router.dispatch(
    scene,
    @input.PointerInput::wheel(
      @math.Vec2::new(45.0, 45.0),
      -12.5,
      48.0,
      pointer_id=2,
    ),
  )
  assert_eq(wheel_res.target(), Some(btn_a))
  assert_eq(router.hover_target(2), Some(btn_a))
  assert_eq(router.last_world_pos(2), Some(@math.Vec2::new(45.0, 45.0)))
  // Verify wheel payload propagated onto bubbling Wheel event.
  let mut saw_wheel = false
  for i = 0; i < wheel_res.events().length(); i = i + 1 {
    let ev = wheel_res.events()[i]
    if ev.kind() == Wheel && ev.current_target() == btn_a {
      assert_eq(ev.delta_x(), -12.5)
      assert_eq(ev.delta_y(), 48.0)
      saw_wheel = true
    }
  }
  assert_true(saw_wheel)

  // Pointer 0 leaves viewport -> bottom-up Leave, clears position, sync_hover does NOT re-enter.
  trace.clear()
  ignore(router.pointer_leave_viewport(scene, 0))
  assert_eq(trace, [
    (0, Leave, btn_b),
    (0, Leave, group_b),
    (0, Leave, panel),
    (0, Leave, root),
  ])
  assert_eq(router.hover_path(0), [])
  assert_true(!target_mismatch.val)
  assert_eq(router.last_world_pos(0), None)
  trace.clear()
  let sync_after_leave = router.sync_hover(scene)
  assert_eq(sync_after_leave.events(), [])
  assert_eq(router.hover_path(0), [])
  assert_true(!target_mismatch.val)

  router.dispose()
  scene.dispose()
  assert_eq(router.diagnostics().active_pointers, 0)
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-06: stationary pointer sync_hover reacts to scroll, animation move, visibility, z_index, and node removal" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let scroller = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 200.0, 200.0),
    clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 200.0, 200.0)),
  )
  let item1 = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 200.0, 100.0),
    z_index=1,
  )
  let item2 = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 100.0, 200.0, 100.0),
    z_index=1,
  )
  assert_true(scene.append_child(root, scroller))
  assert_true(scene.append_child(scroller, item1))
  assert_true(scene.append_child(scroller, item2))

  let events_log : Array[(Int32, @input.PointerEventKind, @math.SceneNodeId)] = []
  ignore(
    router.on(item1, Leave, ctx => {
      events_log.push((ctx.event().pointer_id(), Leave, item1))
    }),
  )
  ignore(
    router.on(item2, Enter, ctx => {
      events_log.push((ctx.event().pointer_id(), Enter, item2))
    }),
  )
  ignore(
    router.on(item2, Leave, ctx => {
      events_log.push((ctx.event().pointer_id(), Leave, item2))
    }),
  )

  // Park pointer 0 at (50, 50) over item1.
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(50.0, 50.0), pointer_id=0),
    ),
  )
  assert_eq(router.hover_target(0), Some(item1))

  // 1. Scroll down by 100px: item2 slides under stationary pointer (50, 50).
  assert_true(scene.set_scroll_offset(scroller, @math.Vec2::new(0.0, 100.0)))
  ignore(router.sync_hover(scene))
  assert_eq(router.hover_target(0), Some(item2))
  assert_eq(events_log, [(0, Leave, item1), (0, Enter, item2)])

  // 2. Animation transform moves item2 away -> pointer now hits scroller background.
  events_log.clear()
  assert_true(
    scene.set_local_transform(item2, @math.Transform2D::translate(0.0, 250.0)),
  )
  ignore(router.sync_hover(scene))
  assert_eq(router.hover_target(0), Some(scroller))
  assert_eq(events_log, [(0, Leave, item2)])

  // Reset transform & scroll; add overlapping sibling item3 with lower z_index initially.
  assert_true(scene.set_local_transform(item2, @math.Transform2D::identity()))
  assert_true(scene.set_scroll_offset(scroller, @math.Vec2::zero()))
  let item3 = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 200.0, 100.0),
    z_index=0,
  )
  assert_true(scene.append_child(scroller, item3))
  ignore(router.sync_hover(scene))
  assert_eq(router.hover_target(0), Some(item1))

  // 3. Raise item3 z_index above item1 -> stationary sync_hover switches to item3.
  assert_true(scene.set_z_index(item3, 10))
  ignore(router.sync_hover(scene))
  assert_eq(router.hover_target(0), Some(item3))

  // 4. Hide item3 (visible = false) -> stationary sync_hover falls back to item1.
  assert_true(scene.set_visible(item3, false))
  ignore(router.sync_hover(scene))
  assert_eq(router.hover_target(0), Some(item1))

  // 5. Two pointers (id=10 and id=-2) both hover item1; remove_node(item1) then sync_hover:
  //    must process in ascending pointer_id order (-2, 0, 10), fire Leave on item1 for all
  //    pointers, and clean item1's dead listener bucket before returning!
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(60.0, 60.0), pointer_id=10),
    ),
  )
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(70.0, 70.0), pointer_id=-2),
    ),
  )
  events_log.clear()
  assert_true(scene.remove_node(item1))
  assert_eq(router.listener_count(item1), 1)
  ignore(router.sync_hover(scene))
  assert_eq(events_log, [
    (-2, Leave, item1),
    (0, Leave, item1),
    (10, Leave, item1),
  ])
  assert_eq(router.listener_count(item1), 0)
  assert_eq(router.hover_target(-2), Some(scroller))
  assert_eq(router.hover_target(0), Some(scroller))
  assert_eq(router.hover_target(10), Some(scroller))

  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05: live Pointer Capture cross-boundary drag, clipped scroll transform, singular safety, and Up/Cancel auto-release" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  // Invalid node handle rejected by set_pointer_capture.
  assert_true(!router.set_pointer_capture(0, @math.SceneNodeId::none()))
  assert_true(!router.release_pointer_capture(0))

  let scroller = make_router_box_node(
    scene,
    @math.Rect::new(100.0, 100.0, 120.0, 120.0),
    clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 120.0, 120.0)),
    scroll_offset=@math.Vec2::new(20.0, 30.0),
  )
  let knob = make_router_box_node(
    scene,
    @math.Rect::new(40.0, 50.0, 40.0, 40.0),
  )
  let other = make_router_box_node(
    scene,
    @math.Rect::new(400.0, 400.0, 80.0, 80.0),
  )
  assert_true(scene.append_child(root, scroller))
  assert_true(scene.append_child(scroller, knob))
  assert_true(scene.append_child(root, other))

  // knob world origin = (100 - 20 + 40, 100 - 30 + 50) = (120, 120), size (40, 40).
  let captured_locals : Array[@math.Vec2] = []
  let capture_ok = Ref(false)
  let all_moves_captured = Ref(true)
  let other_enters = Ref(0)
  ignore(
    router.on(knob, Down, ctx => {
      capture_ok.val = router.set_pointer_capture(
        ctx.event().pointer_id(),
        knob,
      )
    }),
  )
  ignore(
    router.on(knob, Move, ctx => {
      let ev = ctx.event()
      if !ev.is_captured() {
        all_moves_captured.val = false
      }
      captured_locals.push(ev.local_pos())
    }),
  )
  ignore(router.on(other, Enter, _ => other_enters.val = other_enters.val + 1))

  // Press Down on knob at (130, 135) -> knob local (10, 15).
  let down_res = router.dispatch(
    scene,
    @input.PointerInput::down(@math.Vec2::new(130.0, 135.0), pointer_id=0),
  )
  assert_eq(down_res.target(), Some(knob))
  assert_true(capture_ok.val)
  assert_eq(router.captured_node(0), Some(knob))
  assert_eq(router.diagnostics().active_captures, 1)

  // Drag far outside knob AND outside scroller clip, directly over `other` at (420, 430):
  // knob local = (420 - 120, 430 - 120) = (300, 310). Hover stays locked on knob!
  let drag_res = router.dispatch(
    scene,
    @input.PointerInput::move_to(@math.Vec2::new(420.0, 430.0), pointer_id=0),
  )
  assert_eq(drag_res.target(), Some(knob))
  assert_true(all_moves_captured.val)
  assert_eq(captured_locals, [@math.Vec2::new(300.0, 310.0)])
  assert_eq(other_enters.val, 0)
  assert_eq(router.hover_target(0), Some(knob))

  // Stationary sync_hover & pointer_leave_viewport keep live capture & hover locked.
  assert_eq(router.sync_hover(scene).events(), [])
  assert_eq(router.pointer_leave_viewport(scene, 0).events(), [])
  assert_eq(router.captured_node(0), Some(knob))

  // Singular transform mid-drag must degrade to Vec2::zero() without NaN.
  assert_true(
    scene.set_local_transform(knob, @math.Transform2D::scale(0.0, 0.0)),
  )
  let sing_res = router.dispatch(
    scene,
    @input.PointerInput::move_to(@math.Vec2::new(425.0, 435.0), pointer_id=0),
  )
  assert_eq(sing_res.target(), Some(knob))
  assert_eq(captured_locals[1], @math.Vec2::zero())
  assert_true(captured_locals[1].is_finite())
  assert_true(scene.set_local_transform(knob, @math.Transform2D::identity()))

  // Release Up over `other` at (420, 430): delivers Up to knob (is_captured=true),
  // auto-releases capture, and immediately transitions Hover from knob -> other!
  let up_res = router.dispatch(
    scene,
    @input.PointerInput::up(@math.Vec2::new(420.0, 430.0), pointer_id=0),
  )
  assert_eq(up_res.target(), Some(knob))
  assert_eq(router.captured_node(0), None)
  assert_eq(router.diagnostics().active_captures, 0)
  assert_eq(router.hover_target(0), Some(other))
  assert_eq(other_enters.val, 1)

  // Live capture + Cancel: releases capture, emits Cancel to captured node, clears hover, NO Enter!
  assert_true(router.set_pointer_capture(0, other))
  let cancel_res = router.dispatch(
    scene,
    @input.PointerInput::cancel(pointer_id=0),
  )
  assert_eq(cancel_res.target(), Some(other))
  assert_eq(router.captured_node(0), None)
  assert_eq(router.hover_path(0), [])
  let kinds : Array[@input.PointerEventKind] = []
  for i = 0; i < cancel_res.events().length(); i = i + 1 {
    kinds.push(cancel_res.events()[i].kind())
  }
  assert_eq(kinds, [Cancel, Leave, Leave])

  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05 & D-04 Scenario C: dead capture unload self-healing across Move, Up, Cancel, and sync_hover" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let under = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 200.0, 200.0),
    z_index=1,
  )
  assert_true(scene.append_child(root, under))

  // --- Subcase C1: Dead capture + Move (captured inside Down, immediately unloaded) ---
  let overlay1 = make_router_box_node(
    scene,
    @math.Rect::new(20.0, 30.0, 100.0, 100.0),
    z_index=10,
  )
  assert_true(scene.append_child(root, overlay1))
  let c1_log : Array[(@input.PointerEventKind, @math.SceneNodeId, @math.Vec2)] = []
  let c1_cap_set = Ref(false)
  let c1_cancel_captured = Ref(false)
  let c1_move_uncaptured = Ref(false)
  ignore(
    router.on(overlay1, Down, ctx => {
      c1_cap_set.val = router.set_pointer_capture(0, overlay1)
      ignore(ctx)
    }),
  )
  ignore(
    router.on(overlay1, Cancel, ctx => {
      let ev = ctx.event()
      c1_cancel_captured.val = ev.is_captured()
      c1_log.push((Cancel, overlay1, ev.local_pos()))
    }),
  )
  ignore(
    router.on(overlay1, Leave, ctx => {
      c1_log.push((Leave, overlay1, ctx.event().local_pos()))
    }),
  )
  ignore(
    router.on(under, Enter, ctx => {
      c1_log.push((Enter, under, ctx.event().local_pos()))
    }),
  )
  ignore(
    router.on(under, Move, ctx => {
      c1_move_uncaptured.val = !ctx.event().is_captured()
      c1_log.push((Move, under, ctx.event().local_pos()))
    }),
  )

  // Press Down at (50, 70) -> overlay1 local (30, 40), captured immediately!
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(50.0, 70.0), pointer_id=0),
    ),
  )
  // Unload overlay1 BEFORE any Move!
  assert_true(scene.remove_node(overlay1))
  let move_res = router.dispatch(
    scene,
    @input.PointerInput::move_to(@math.Vec2::new(60.0, 80.0), pointer_id=0),
  )
  assert_eq(move_res.target(), Some(under))
  assert_true(c1_cap_set.val)
  assert_true(c1_cancel_captured.val)
  assert_true(c1_move_uncaptured.val)
  assert_eq(router.captured_node(0), None)
  assert_eq(router.listener_count(overlay1), 0)
  // Exact order: Cancel (preserving Down local (30,40)!) -> Leave -> Enter under -> Move under!
  assert_eq(c1_log, [
    (Cancel, overlay1, @math.Vec2::new(30.0, 40.0)),
    (Leave, overlay1, @math.Vec2::zero()),
    (Enter, under, @math.Vec2::new(60.0, 80.0)),
    (Move, under, @math.Vec2::new(60.0, 80.0)),
  ])

  // --- Subcase C2: Dead capture + Up MUST NOT deliver Up to newly exposed `under` ---
  let overlay2 = make_router_box_node(
    scene,
    @math.Rect::new(20.0, 30.0, 100.0, 100.0),
    z_index=10,
  )
  assert_true(scene.append_child(root, overlay2))
  let under_ups = Ref(0)
  let c2_cancels = Ref(0)
  let c2_leaves = Ref(0)
  ignore(router.on(under, Up, _ => under_ups.val = under_ups.val + 1))
  ignore(router.on(overlay2, Cancel, _ => c2_cancels.val = c2_cancels.val + 1))
  ignore(router.on(overlay2, Leave, _ => c2_leaves.val = c2_leaves.val + 1))
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(50.0, 70.0), pointer_id=1),
    ),
  )
  assert_true(router.set_pointer_capture(1, overlay2))
  assert_true(scene.remove_node(overlay2))
  let up_res = router.dispatch(
    scene,
    @input.PointerInput::up(@math.Vec2::new(55.0, 75.0), pointer_id=1),
  )
  assert_eq(up_res.target(), None)
  assert_eq(c2_cancels.val, 1)
  assert_eq(c2_leaves.val, 1)
  assert_eq(under_ups.val, 0)
  assert_eq(router.listener_count(overlay2), 0)
  assert_eq(router.hover_target(1), Some(under))

  // --- Subcase C3: Dead capture + Cancel emits EXACTLY ONE Cancel, bottom-up Leave, ZERO Enter ---
  let overlay3 = make_router_box_node(
    scene,
    @math.Rect::new(20.0, 30.0, 100.0, 100.0),
    z_index=10,
  )
  assert_true(scene.append_child(root, overlay3))
  let c3_log : Array[(@input.PointerEventKind, @math.SceneNodeId)] = []
  ignore(router.on(overlay3, Cancel, _ => c3_log.push((Cancel, overlay3))))
  ignore(router.on(overlay3, Leave, _ => c3_log.push((Leave, overlay3))))
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(50.0, 70.0), pointer_id=2),
    ),
  )
  assert_true(router.set_pointer_capture(2, overlay3))
  assert_true(scene.remove_node(overlay3))
  let cancel_res = router.dispatch(
    scene,
    @input.PointerInput::cancel(pointer_id=2),
  )
  assert_eq(cancel_res.target(), Some(overlay3))
  assert_eq(c3_log, [(Cancel, overlay3), (Leave, overlay3)])
  assert_eq(router.listener_count(overlay3), 0)
  assert_eq(router.hover_path(2), [])
  // Ensure ZERO Enter and only ONE Cancel in cancel_res.events().
  let mut cancel_count = 0
  let mut enter_count = 0
  for i = 0; i < cancel_res.events().length(); i = i + 1 {
    match cancel_res.events()[i].kind() {
      Cancel => cancel_count = cancel_count + 1
      Enter => enter_count = enter_count + 1
      _ => ()
    }
  }
  assert_eq(cancel_count, 1)
  assert_eq(enter_count, 0)

  // --- Subcase C4: OwnerScope::dispose() mid-drag + stationary sync_hover ---
  let drag_scope = rt.create_scope()
  let overlay4 = make_router_box_node(
    scene,
    @math.Rect::new(20.0, 30.0, 100.0, 100.0),
    z_index=10,
    scope=drag_scope,
  )
  assert_true(scene.append_child(root, overlay4))
  let c4_cancels = Ref(0)
  ignore(router.on(overlay4, Cancel, _ => c4_cancels.val = c4_cancels.val + 1))
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(40.0, 50.0), pointer_id=3),
    ),
  )
  assert_true(router.set_pointer_capture(3, overlay4))
  drag_scope.dispose()
  assert_true(!scene.contains(overlay4))
  ignore(router.sync_hover(scene))
  assert_eq(c4_cancels.val, 1)
  assert_eq(router.captured_node(3), None)
  assert_eq(router.listener_count(overlay4), 0)
  assert_eq(router.hover_target(3), Some(under))

  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-07: bubbling coordinates, stop_propagation, stop_immediate_propagation, and reentrant listener mutations" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let parent = make_router_box_node(
    scene,
    @math.Rect::new(100.0, 50.0, 200.0, 200.0),
  )
  let child = make_router_box_node(
    scene,
    @math.Rect::new(20.0, 30.0, 80.0, 80.0),
  )
  assert_true(scene.append_child(root, parent))
  assert_true(scene.append_child(parent, child))

  // 1. Full bubbling coordinate check: world (140, 100) ->
  //    child local (20, 20), parent local (40, 50), root local (140, 100).
  let bubble_log : Array[(@math.SceneNodeId, @math.Vec2, @math.Vec2)] = []
  let h_child1 = router.on(child, Down, ctx => {
    let ev = ctx.event()
    bubble_log.push(
      (ev.current_target(), ev.local_pos(), ev.target_local_pos()),
    )
  })
  let h_parent = router.on(parent, Down, ctx => {
    let ev = ctx.event()
    bubble_log.push(
      (ev.current_target(), ev.local_pos(), ev.target_local_pos()),
    )
  })
  let h_root = router.on(root, Down, ctx => {
    let ev = ctx.event()
    bubble_log.push(
      (ev.current_target(), ev.local_pos(), ev.target_local_pos()),
    )
  })

  let r1 = router.dispatch(
    scene,
    @input.PointerInput::down(@math.Vec2::new(140.0, 100.0)),
  )
  assert_true(!r1.propagation_stopped())
  assert_eq(bubble_log, [
    (child, @math.Vec2::new(20.0, 20.0), @math.Vec2::new(20.0, 20.0)),
    (parent, @math.Vec2::new(40.0, 50.0), @math.Vec2::new(20.0, 20.0)),
    (root, @math.Vec2::new(140.0, 100.0), @math.Vec2::new(20.0, 20.0)),
  ])
  assert_true(router.off(h_child1))
  assert_true(router.off(h_parent))
  assert_true(router.off(h_root))

  // 2. stop_propagation() runs sibling listener on same node, blocks parent & root.
  let order : Array[String] = []
  let sp_flags = Ref((false, true))
  let h_sp1 = router.on(child, Down, ctx => {
    order.push("child_1")
    ctx.stop_propagation()
    sp_flags.val = (
      ctx.is_propagation_stopped(),
      ctx.is_immediate_propagation_stopped(),
    )
  })
  let h_sp2 = router.on(child, Down, _ => order.push("child_2"))
  let h_sp_parent = router.on(parent, Down, _ => order.push("parent"))
  let r2 = router.dispatch(
    scene,
    @input.PointerInput::down(@math.Vec2::new(140.0, 100.0)),
  )
  assert_true(r2.propagation_stopped())
  assert_eq(sp_flags.val, (true, false))
  assert_eq(order, ["child_1", "child_2"])
  assert_true(router.off(h_sp1))
  assert_true(router.off(h_sp2))
  assert_true(router.off(h_sp_parent))

  // 3. stop_immediate_propagation() blocks sibling listener AND parent.
  order.clear()
  let sip_flags = Ref((false, false))
  let h_sip1 = router.on(child, Down, ctx => {
    order.push("child_1")
    ctx.stop_immediate_propagation()
    sip_flags.val = (
      ctx.is_propagation_stopped(),
      ctx.is_immediate_propagation_stopped(),
    )
  })
  let h_sip2 = router.on(child, Down, _ => order.push("child_2"))
  let h_sip_parent = router.on(parent, Down, _ => order.push("parent"))
  let r3 = router.dispatch(
    scene,
    @input.PointerInput::down(@math.Vec2::new(140.0, 100.0)),
  )
  assert_true(r3.propagation_stopped())
  assert_eq(sip_flags.val, (true, true))
  assert_eq(order, ["child_1"])
  assert_true(router.off(h_sip1))
  assert_true(router.off(h_sip2))
  assert_true(router.off(h_sip_parent))

  // 4. Reentrant mutation during dispatch:
  //    - listener 1 unregisters listener 2 (must NOT invoke listener 2),
  //    - listener 1 registers listener 3 (must NOT invoke listener 3 until next dispatch),
  //    - listener 1 disposes parent_scope owning parent listener (must NOT invoke parent).
  order.clear()
  let parent_scope = rt.create_scope()
  let h_victim_ref : Ref[@input.ListenerHandle] = Ref(
    @input.ListenerHandle::none(),
  )
  let h_re1 = router.on(child, Down, _ => {
    order.push("re_1")
    ignore(router.off(h_victim_ref.val))
    parent_scope.dispose()
    ignore(router.on(child, Down, _ => order.push("re_3_added")))
  })
  let h_re2 = router.on(child, Down, _ => order.push("re_2_victim"))
  h_victim_ref.val = h_re2
  ignore(
    router.on(
      parent,
      Down,
      _ => order.push("parent_disposed"),
      scope=parent_scope,
    ),
  )

  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(140.0, 100.0)),
    ),
  )
  assert_eq(order, ["re_1"])
  // Next dispatch invokes re_1 and re_3_added.
  assert_true(router.off(h_re1))
  order.clear()
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(140.0, 100.0)),
    ),
  )
  assert_eq(order, ["re_3_added"])

  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-07: OwnerScope explicit & ambient cleanup, dead scope rejection, idempotent manual off, and zero-leak diagnostics" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let node = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  assert_true(scene.append_child(root, node))

  // 1. Reject invalid node handle and already-disposed OwnerScope with zero pollution.
  assert_true(router.on(@math.SceneNodeId::none(), Down, _ => ()).is_none())
  let dead_scope = rt.create_scope()
  dead_scope.dispose()
  assert_true(router.on(node, Down, _ => (), scope=dead_scope).is_none())
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())

  // 2. Explicit live OwnerScope + manual off frees child scope in O(1) before parent disposes.
  let explicit_scope = rt.create_scope()
  let h1 = router.on(node, Down, _ => (), scope=explicit_scope)
  let h2 = router.on(node, Up, _ => (), scope=explicit_scope)
  assert_true(h1.is_valid())
  assert_true(h2.is_valid())
  assert_eq(router.diagnostics().active_listeners, 2)
  assert_eq(router.diagnostics().active_listener_scopes, 2)
  assert_eq(rt.diagnostics().active_scopes, 3) // explicit_scope + 2 child scopes

  assert_true(router.off(h1))
  assert_true(!router.off(h1)) // idempotent!
  assert_eq(router.diagnostics().active_listeners, 1)
  assert_eq(router.diagnostics().active_listener_scopes, 1)
  assert_eq(rt.diagnostics().active_scopes, 2) // explicit_scope + 1 child scope

  // Simulate historical pointer activity before disposing scope.
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(50.0, 50.0), pointer_id=0),
    ),
  )
  assert_eq(router.diagnostics().active_pointers, 1)

  // Disposing explicit_scope cleans remaining listener & scope; is_clean() is true even with active_pointers=1!
  explicit_scope.dispose()
  assert_eq(router.diagnostics().active_listeners, 0)
  assert_eq(router.diagnostics().active_listener_scopes, 0)
  assert_eq(router.diagnostics().active_pointers, 1)
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())

  // 3. Ambient rt.with_scope attachment.
  let ambient_scope = rt.create_scope()
  let ambient_hits = Ref(0)
  let h_amb = rt.with_scope(ambient_scope, () => {
    router.on(node, Down, _ => ambient_hits.val = ambient_hits.val + 1)
  })
  assert_true(h_amb.is_valid())
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(50.0, 50.0)),
    ),
  )
  assert_eq(ambient_hits.val, 1)
  ambient_scope.dispose()
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(50.0, 50.0)),
    ),
  )
  assert_eq(ambient_hits.val, 1)
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())

  // 4. prune_dead_nodes cleans dead node buckets and disposes their child scopes.
  let long_scope = rt.create_scope()
  let temp_node = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  assert_true(scene.append_child(root, temp_node))
  ignore(router.on(temp_node, Move, _ => (), scope=long_scope))
  ignore(router.on(temp_node, Wheel, _ => (), scope=long_scope))
  assert_true(scene.remove_node(temp_node))
  assert_eq(router.prune_dead_nodes(scene), 2)
  assert_eq(router.prune_dead_nodes(scene), 0)
  assert_eq(router.diagnostics().active_listeners, 0)
  assert_eq(router.diagnostics().active_listener_scopes, 0)
  long_scope.dispose()

  router.dispose()
  router.dispose() // idempotent!
  scene.dispose()
  assert_eq(router.diagnostics().active_pointers, 0)
  assert_eq(router.diagnostics().active_captures, 0)
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-05 & REQ-06: non-captured Cancel, unhovered dead capture cleanup, rotated capture coords, sync_hover_for_pointer, and remove_pointer" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let box_a = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  let box_b = make_router_box_node(
    scene,
    @math.Rect::new(200.0, 0.0, 100.0, 100.0),
  )
  // 90-degree rotated, 2x scaled box at (400, 100).
  let rotated = make_router_box_node(
    scene,
    @math.Rect::new(400.0, 100.0, 50.0, 50.0),
    local_transform=@math.Transform2D::scale(2.0, 2.0).compose(
      @math.Transform2D::rotate(@core_math.PI / 2.0),
    ),
  )
  assert_true(scene.append_child(root, box_a))
  assert_true(scene.append_child(root, box_b))
  assert_true(scene.append_child(root, rotated))

  // 1. Non-captured Cancel on empty hover path -> empty events, target None.
  let empty_cancel = router.dispatch(
    scene,
    @input.PointerInput::cancel(pointer_id=99),
  )
  assert_eq(empty_cancel.events(), [])
  assert_eq(empty_cancel.target(), None)
  assert_true(router.remove_pointer(99))
  assert_true(!router.remove_pointer(99))

  // 2. Non-captured Cancel on live hovered target -> Cancel (is_captured=false) + bottom-up Leave, NO Enter.
  let nc_log : Array[(@input.PointerEventKind, @math.SceneNodeId, Bool)] = []
  ignore(
    router.on(box_a, Cancel, ctx => {
      nc_log.push((Cancel, box_a, ctx.event().is_captured()))
    }),
  )
  ignore(
    router.on(box_a, Leave, ctx => {
      nc_log.push((Leave, box_a, ctx.event().is_captured()))
    }),
  )
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(25.0, 35.0), pointer_id=0),
    ),
  )
  let nc_res = router.dispatch(scene, @input.PointerInput::cancel(pointer_id=0))
  assert_eq(nc_res.target(), Some(box_a))
  assert_eq(nc_log, [(Cancel, box_a, false), (Leave, box_a, false)])
  assert_eq(router.hover_path(0), [])

  // 3. Dead capture NOT in hover_path: hover box_a, capture box_b, remove box_b, dispatch Wheel over box_a:
  //    box_b receives Cancel AND its dead listener bucket is still cleaned!
  let dead_b_cancels = Ref(0)
  let box_a_wheels = Ref(0)
  ignore(
    router.on(box_b, Cancel, _ => dead_b_cancels.val = dead_b_cancels.val + 1),
  )
  ignore(router.on(box_b, Move, _ => ()))
  ignore(
    router.on(box_a, Wheel, ctx => {
      if !ctx.event().is_captured() {
        box_a_wheels.val = box_a_wheels.val + 1
      }
    }),
  )
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(30.0, 30.0), pointer_id=0),
    ),
  )
  assert_eq(router.hover_target(0), Some(box_a))
  assert_true(router.set_pointer_capture(0, box_b))
  assert_true(scene.remove_node(box_b))
  let wheel_heal = router.dispatch(
    scene,
    @input.PointerInput::wheel(
      @math.Vec2::new(30.0, 30.0),
      0.0,
      -24.0,
      pointer_id=0,
    ),
  )
  assert_eq(wheel_heal.target(), Some(box_a))
  assert_eq(dead_b_cancels.val, 1)
  assert_eq(box_a_wheels.val, 1)
  assert_eq(router.listener_count(box_b), 0)
  assert_eq(router.captured_node(0), None)

  // 4. Live capture on rotated+scaled node: verify real-time world_to_local_point accuracy & release_pointer_capture.
  assert_true(router.set_pointer_capture(0, rotated))
  let rot_local = Ref(@math.Vec2::zero())
  ignore(
    router.on(rotated, Wheel, ctx => {
      if ctx.event().is_captured() {
        rot_local.val = ctx.event().local_pos()
      }
    }),
  )
  // For rotated node: W_self = T(400, 100) * S(2, 2) * R(+90deg).
  // Local (10, 5) -> R(+90): (-5, 10) -> S(2,2): (-10, 20) -> T(400,100): (390, 120).
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::wheel(
        @math.Vec2::new(390.0, 120.0),
        0.0,
        10.0,
        pointer_id=0,
      ),
    ),
  )
  assert_true((rot_local.val.x() - 10.0).abs() < 1.0e-9)
  assert_true((rot_local.val.y() - 5.0).abs() < 1.0e-9)
  assert_true(router.release_pointer_capture(0))
  assert_true(!router.release_pointer_capture(0))

  // 5. sync_hover_for_pointer updates only the requested pointer and ignores unknown ids.
  assert_eq(router.sync_hover_for_pointer(scene, 777).events(), [])
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(40.0, 40.0), pointer_id=1),
    ),
  )
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(45.0, 45.0), pointer_id=2),
    ),
  )
  assert_true(scene.set_visible(box_a, false))
  let s1 = router.sync_hover_for_pointer(scene, 1)
  assert_eq(s1.target(), None)
  assert_eq(router.hover_target(1), None)
  // Pointer 2 has not been synced yet -> still holds stale box_a until synced.
  assert_eq(router.hover_target(2), Some(box_a))
  ignore(router.sync_hover_for_pointer(scene, 2))
  assert_eq(router.hover_target(2), None)

  // 6. Dead capture + pointer_leave_viewport self-heals cleanly without hanging listeners.
  let box_c = make_router_box_node(scene, @math.Rect::new(0.0, 0.0, 60.0, 60.0))
  assert_true(scene.append_child(root, box_c))
  let c_cancels = Ref(0)
  ignore(router.on(box_c, Cancel, _ => c_cancels.val = c_cancels.val + 1))
  assert_true(router.set_pointer_capture(5, box_c))
  assert_true(scene.remove_node(box_c))
  ignore(router.pointer_leave_viewport(scene, 5))
  assert_eq(c_cancels.val, 1)
  assert_eq(router.captured_node(5), None)
  assert_eq(router.listener_count(box_c), 0)

  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "DEF-01 regression 1: pointer A hovers and pointer B captures same dead node; A dispatch(Move) then B dispatch(Move)" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let bg = make_router_box_node(scene, @math.Rect::new(0.0, 0.0, 200.0, 200.0))
  let target = make_router_box_node(
    scene,
    @math.Rect::new(20.0, 20.0, 100.0, 100.0),
    z_index=10,
  )
  assert_true(scene.append_child(root, bg))
  assert_true(scene.append_child(root, target))

  let scope = rt.create_scope()
  let log : Array[(Int32, @input.PointerEventKind)] = []
  ignore(
    router.on(
      target,
      Cancel,
      ctx => log.push((ctx.event().pointer_id(), Cancel)),
      scope~,
    ),
  )
  ignore(
    router.on(
      target,
      Leave,
      ctx => log.push((ctx.event().pointer_id(), Leave)),
      scope~,
    ),
  )

  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(50.0, 50.0), pointer_id=0),
    ),
  )
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(60.0, 60.0), pointer_id=1),
    ),
  )
  assert_true(router.set_pointer_capture(1, target))

  // Unload target while pointer 0 hovers and pointer 1 captures+hovers it.
  assert_true(scene.remove_node(target))

  // Pointer 0 moves first: triggers its Leave, MUST preserve target's listeners for pointer 1!
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(55.0, 55.0), pointer_id=0),
    ),
  )
  assert_eq(log, [(0, Leave)])
  assert_eq(router.listener_count(target), 2)

  // Pointer 1 moves next: MUST still receive Cancel + Leave, then immediately clean target's dead bucket & scopes!
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(65.0, 65.0), pointer_id=1),
    ),
  )
  assert_eq(log, [(0, Leave), (1, Cancel), (1, Leave)])
  assert_eq(router.listener_count(target), 0)
  assert_eq(router.diagnostics().active_listener_scopes, 0)
  assert_true(router.diagnostics().is_clean())

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "DEF-01 regression 2: pointers A and B hover same dead node; sequential sync_hover_for_pointer(A) then (B)" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let target = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 120.0, 120.0),
  )
  assert_true(scene.append_child(root, target))

  let scope = rt.create_scope()
  let leave_pids : Array[Int32] = []
  ignore(
    router.on(
      target,
      Leave,
      ctx => leave_pids.push(ctx.event().pointer_id()),
      scope~,
    ),
  )

  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(30.0, 30.0), pointer_id=0),
    ),
  )
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(40.0, 40.0), pointer_id=1),
    ),
  )
  assert_true(scene.remove_node(target))

  ignore(router.sync_hover_for_pointer(scene, 0))
  assert_eq(leave_pids, [0])
  assert_eq(router.listener_count(target), 1)

  ignore(router.sync_hover_for_pointer(scene, 1))
  assert_eq(leave_pids, [0, 1])
  assert_eq(router.listener_count(target), 0)
  assert_eq(router.diagnostics().active_listener_scopes, 0)
  assert_true(router.diagnostics().is_clean())

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "DEF-01 regression 3: pointers A and B both capture same dead node; separate dispatches preserve Cancel+Leave for both" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let target = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 120.0, 120.0),
  )
  assert_true(scene.append_child(root, target))

  let scope = rt.create_scope()
  let log : Array[(Int32, @input.PointerEventKind)] = []
  ignore(
    router.on(
      target,
      Cancel,
      ctx => log.push((ctx.event().pointer_id(), Cancel)),
      scope~,
    ),
  )
  ignore(
    router.on(
      target,
      Leave,
      ctx => log.push((ctx.event().pointer_id(), Leave)),
      scope~,
    ),
  )

  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(30.0, 30.0), pointer_id=0),
    ),
  )
  assert_true(router.set_pointer_capture(0, target))
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(40.0, 40.0), pointer_id=1),
    ),
  )
  assert_true(router.set_pointer_capture(1, target))
  assert_true(scene.remove_node(target))

  // Pointer 0 dispatches Up first; target listeners must stay alive for pointer 1.
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::up(@math.Vec2::new(35.0, 35.0), pointer_id=0),
    ),
  )
  assert_eq(log, [(0, Cancel), (0, Leave)])
  assert_eq(router.listener_count(target), 2)

  // Pointer 1 dispatches Cancel next; receives Cancel+Leave and triggers immediate cleanup.
  ignore(router.dispatch(scene, @input.PointerInput::cancel(pointer_id=1)))
  assert_eq(log, [(0, Cancel), (0, Leave), (1, Cancel), (1, Leave)])
  assert_eq(router.listener_count(target), 0)
  assert_eq(router.diagnostics().active_listener_scopes, 0)
  assert_true(router.diagnostics().is_clean())

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "DEF-01 regression 4: pointers A and B hover same dead node; A pointer_leave_viewport then sync_hover" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let target = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 120.0, 120.0),
  )
  assert_true(scene.append_child(root, target))

  let scope = rt.create_scope()
  let leave_pids : Array[Int32] = []
  ignore(
    router.on(
      target,
      Leave,
      ctx => leave_pids.push(ctx.event().pointer_id()),
      scope~,
    ),
  )

  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(30.0, 30.0), pointer_id=0),
    ),
  )
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(40.0, 40.0), pointer_id=1),
    ),
  )
  assert_true(scene.remove_node(target))

  ignore(router.pointer_leave_viewport(scene, 0))
  assert_eq(leave_pids, [0])
  assert_eq(router.listener_count(target), 1)

  ignore(router.sync_hover(scene))
  assert_eq(leave_pids, [0, 1])
  assert_eq(router.listener_count(target), 0)
  assert_eq(router.diagnostics().active_listener_scopes, 0)
  assert_true(router.diagnostics().is_clean())

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "DEF-01 regression 5: sync_hover preserves dead node bucket while pointer B holds live capture on another node, then cleans on B Up" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let dead_item = make_router_box_node(
    scene,
    @math.Rect::new(0.0, 0.0, 120.0, 120.0),
  )
  let live_cap = make_router_box_node(
    scene,
    @math.Rect::new(200.0, 0.0, 120.0, 120.0),
  )
  assert_true(scene.append_child(root, dead_item))
  assert_true(scene.append_child(root, live_cap))

  let scope = rt.create_scope()
  let leave_pids : Array[Int32] = []
  ignore(
    router.on(
      dead_item,
      Leave,
      ctx => leave_pids.push(ctx.event().pointer_id()),
      scope~,
    ),
  )

  // Both pointer 0 and pointer 1 hover dead_item; pointer 1 also holds live capture on live_cap.
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(30.0, 30.0), pointer_id=0),
    ),
  )
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(40.0, 40.0), pointer_id=1),
    ),
  )
  assert_true(router.set_pointer_capture(1, live_cap))

  // Remove dead_item and run sync_hover:
  // Pointer 0 leaves dead_item; pointer 1 stays locked on live_cap so dead_item remains in pointer 1's hover_path!
  assert_true(scene.remove_node(dead_item))
  ignore(router.sync_hover(scene))
  assert_eq(leave_pids, [0])
  assert_eq(router.listener_count(dead_item), 1)
  assert_eq(router.diagnostics().active_listener_scopes, 1)

  // Pointer 1 releases live_cap via Up -> reconciles hover, triggers dead_item Leave for pointer 1,
  // and immediately cleans dead_item's dead listener bucket and @delta child scope!
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::up(@math.Vec2::new(250.0, 50.0), pointer_id=1),
    ),
  )
  assert_eq(leave_pids, [0, 1])
  assert_eq(router.listener_count(dead_item), 0)
  assert_eq(router.diagnostics().active_listener_scopes, 0)
  assert_true(router.diagnostics().is_clean())

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
