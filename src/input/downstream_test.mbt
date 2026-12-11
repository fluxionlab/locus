///|
/// End-to-end downstream consumption test simulating Q-07 root facade & desktop
/// canvas host integration:
/// - `@delta` reactive bindings (`Atom`, `OwnerScope`) driving `SceneGraph`
///   scroll, animation transform, visibility, and modal lifecycle,
/// - `flush_frame()` + `hit_test` / `hit_test_xy` / `spatial_pruned()`,
/// - `PointerRouter` wheel scrolling + stationary `sync_hover`, cross-boundary
///   drag capture, concurrent multi-pointer with `stop_propagation()`,
///   mid-drag `OwnerScope::dispose()` self-healing, and triple zero-leak
///   diagnostics (`router`, `scene`, `rt`).
test "REQ-08 downstream Q-07 consumption: reactive scene + flush_frame + hit_test + PointerRouter end-to-end" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let router = @input.PointerRouter::new(rt)
  let root = scene.root()

  let app_scope = rt.create_scope()
  let scroll_y = rt.with_scope(app_scope, () => @delta.atom(rt, 0.0))
  let knob_x = rt.with_scope(app_scope, () => @delta.atom(rt, 10.0))

  // Workspace background box.
  let workspace = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(245, 245, 248)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 800.0, 600.0),
    scope=app_scope,
  )
  assert_true(scene.append_child(root, workspace))

  // Rounded-corner clipped scroll pane (100, 50, 240, 200), corner radius 20.
  let clip_rrect = @math.RoundedRect::uniform(
    @math.Rect::new(0.0, 0.0, 240.0, 200.0),
    20.0,
  )
  let scroll_pane = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(
        @math.Color::from_rgb8(255, 255, 255),
        radii=@math.CornerRadii::uniform(20.0),
      ),
      clip=@primitive.ClipShape::rounded_rect(clip_rrect),
    ),
    rect=@math.Rect::new(100.0, 50.0, 240.0, 200.0),
    scope=app_scope,
  )
  assert_true(scene.append_child(workspace, scroll_pane))
  assert_true(
    scene.bind_scroll_offset(
      scroll_pane,
      () => @math.Vec2::new(0.0, scroll_y.get()),
      scope=app_scope,
    ),
  )

  // Two stacked list rows inside scroll_pane.
  let row0 = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(220, 230, 250)),
    ),
    rect=@math.Rect::new(0.0, 0.0, 240.0, 100.0),
    scope=app_scope,
  )
  let row1 = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 240, 220)),
    ),
    rect=@math.Rect::new(0.0, 100.0, 240.0, 100.0),
    scope=app_scope,
  )
  assert_true(scene.append_child(scroll_pane, row0))
  assert_true(scene.append_child(scroll_pane, row1))

  // Slider track & draggable knob at (100, 320, 240, 40).
  let slider_track = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(210, 210, 215)),
    ),
    rect=@math.Rect::new(100.0, 320.0, 240.0, 40.0),
    scope=app_scope,
  )
  let slider_knob = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(
        @math.Color::from_rgb8(40, 120, 240),
        radii=@math.CornerRadii::uniform(8.0),
      ),
    ),
    rect=@math.Rect::new(0.0, 4.0, 32.0, 32.0),
    scope=app_scope,
  )
  assert_true(scene.append_child(workspace, slider_track))
  assert_true(scene.append_child(slider_track, slider_knob))
  assert_true(
    scene.bind_local_transform(
      slider_knob,
      () => @math.Transform2D::translate(knob_x.get(), 0.0),
      scope=app_scope,
    ),
  )

  // Floating HUD overlay (BoxNone) with an interactive toolbar button.
  let hud_overlay = scene.create_node(
    visual=@primitive.NodeVisual::container(
      pointer_events=@primitive.PointerEvents::BoxNone,
    ),
    rect=@math.Rect::new(0.0, 0.0, 800.0, 600.0),
    z_index=50,
    scope=app_scope,
  )
  let hud_btn = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(240, 90, 90)),
    ),
    rect=@math.Rect::new(600.0, 20.0, 80.0, 36.0),
    scope=app_scope,
  )
  assert_true(scene.append_child(root, hud_overlay))
  assert_true(scene.append_child(hud_overlay, hud_btn))

  ignore(scene.flush_frame())

  // Wire listeners inside app_scope (ambient + explicit).
  let workspace_downs = Ref(0)
  let hud_clicks = Ref(0)
  let knob_capture_ok = Ref(false)
  let hovered_rows : Array[(@input.PointerEventKind, @math.SceneNodeId)] = []

  rt.with_scope(app_scope, () => {
    ignore(
      router.on(workspace, Down, _ => {
        workspace_downs.val = workspace_downs.val + 1
      }),
    )
    ignore(
      router.on(scroll_pane, Wheel, ctx => {
        scroll_y.set(scroll_y.get() + ctx.event().delta_y())
        ctx.stop_propagation()
      }),
    )
    ignore(router.on(row0, Leave, _ => hovered_rows.push((Leave, row0))))
    ignore(router.on(row1, Enter, _ => hovered_rows.push((Enter, row1))))
    ignore(
      router.on(slider_knob, Down, ctx => {
        knob_capture_ok.val = router.set_pointer_capture(
          ctx.event().pointer_id(),
          slider_knob,
        )
        ctx.stop_propagation()
      }),
    )
    ignore(
      router.on(slider_knob, Move, ctx => {
        if ctx.event().is_captured() {
          // Track world x = 100 -> clamp knob_x within [0, 208].
          let rel_x = ctx.event().world_pos().x() - 100.0 - 16.0
          let clamped = if rel_x < 0.0 {
            0.0
          } else if rel_x > 208.0 {
            208.0
          } else {
            rel_x
          }
          knob_x.set(clamped)
        }
      }),
    )
    ignore(
      router.on(hud_btn, Down, ctx => {
        hud_clicks.val = hud_clicks.val + 1
        ctx.stop_propagation()
      }),
    )
  })

  // 1. Verify raw non-finite host coords are rejected cleanly via hit_test_xy.
  assert_eq(@input.hit_test_xy(scene, 0.0 / 0.0, 50.0), None)
  // Rounded-corner chamfer of scroll_pane at (102, 52) misses row0 and hits workspace.
  let chamfer_hit = @input.hit_test(
    scene,
    @math.Vec2::new(102.0, 52.0),
    options=@input.HitTestOptions::spatial_pruned(),
  )
  assert_eq(chamfer_hit.map(h => h.target()), Some(workspace))

  // 2. Hover row0 at (180, 100), then send Wheel(0, 100) -> reactive scroll_y updates ->
  //    flush_frame() -> stationary sync_hover() transitions hover from row0 -> row1!
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(180.0, 100.0), pointer_id=0),
      options=@input.HitTestOptions::spatial_pruned(),
    ),
  )
  assert_eq(router.hover_target(0), Some(row0))

  let wheel_res = router.dispatch(
    scene,
    @input.PointerInput::wheel(
      @math.Vec2::new(180.0, 100.0),
      0.0,
      100.0,
      pointer_id=0,
    ),
  )
  assert_true(wheel_res.propagation_stopped())
  assert_eq(scroll_y.get(), 100.0)
  let scroll_dmg = scene.flush_frame()
  assert_true(!scroll_dmg.is_empty())

  ignore(
    router.sync_hover(scene, options=@input.HitTestOptions::spatial_pruned()),
  )
  assert_eq(router.hover_target(0), Some(row1))
  assert_eq(hovered_rows, [(Leave, row0), (Enter, row1)])

  // 3. Drag slider knob with pointer 0 while pointer 2 clicks HUD button concurrently!
  //    slider_knob world origin = (100 + 10, 320 + 4) = (110, 324), center = (126, 340).
  let down_knob = router.dispatch(
    scene,
    @input.PointerInput::down(
      @math.Vec2::new(126.0, 340.0),
      pointer_id=0,
      button=Left,
      modifiers=@input.KeyModifiers::new(shift=true),
    ),
  )
  assert_eq(down_knob.target(), Some(slider_knob))
  assert_true(knob_capture_ok.val)
  assert_true(down_knob.propagation_stopped())
  assert_eq(workspace_downs.val, 0) // stop_propagation blocked workspace!
  assert_eq(router.captured_node(0), Some(slider_knob))

  // Pointer 2 taps HUD button while pointer 0 holds capture.
  let tap_hud = router.dispatch(
    scene,
    @input.PointerInput::down(@math.Vec2::new(640.0, 35.0), pointer_id=2),
  )
  assert_eq(tap_hud.target(), Some(hud_btn))
  assert_eq(hud_clicks.val, 1)
  assert_eq(workspace_downs.val, 0)
  assert_eq(router.captured_node(0), Some(slider_knob))

  // Pointer 0 drags far outside slider_track to (266, 520) -> knob_x becomes 150.0!
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::move_to(@math.Vec2::new(266.0, 520.0), pointer_id=0),
    ),
  )
  assert_eq(knob_x.get(), 150.0)
  ignore(scene.flush_frame())

  // Release pointer 0 over workspace -> capture released, hover lands on workspace.
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::up(@math.Vec2::new(266.0, 520.0), pointer_id=0),
    ),
  )
  assert_eq(router.captured_node(0), None)
  assert_eq(router.hover_target(0), Some(workspace))

  // Verify hit_test at knob's new world position (100 + 150 + 16, 340) = (266, 340) hits slider_knob!
  assert_eq(
    @input.hit_test(
      scene,
      @math.Vec2::new(266.0, 340.0),
      options=@input.HitTestOptions::spatial_pruned(),
    ).map(h => h.target()),
    Some(slider_knob),
  )

  // 4. Ephemeral modal dialog mounted in its own OwnerScope: capture pointer,
  //    then dispose modal_scope mid-drag -> sync_hover cleanly recovers hover to workspace!
  let modal_scope = rt.create_scope()
  let modal = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(255, 250, 240)),
    ),
    rect=@math.Rect::new(200.0, 150.0, 300.0, 200.0),
    z_index=100,
    scope=modal_scope,
  )
  assert_true(scene.append_child(root, modal))
  ignore(scene.flush_frame())
  ignore(
    router.dispatch(
      scene,
      @input.PointerInput::down(@math.Vec2::new(350.0, 250.0), pointer_id=0),
    ),
  )
  assert_true(router.set_pointer_capture(0, modal))
  modal_scope.dispose()
  ignore(scene.flush_frame())
  ignore(router.sync_hover(scene))
  assert_eq(router.captured_node(0), None)
  assert_eq(router.hover_target(0), Some(workspace))

  // 5. Tear down app_scope: listeners & scene nodes & reactive bindings must all auto-clean!
  app_scope.dispose()
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())

  router.dispose()
  scene.dispose()
  assert_eq(router.diagnostics().active_pointers, 0)
  assert_eq(router.diagnostics().active_captures, 0)
  assert_true(router.diagnostics().is_clean())
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
