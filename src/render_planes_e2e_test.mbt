///|
test "e2e: dual-plane sandwich compositor (caret updates, overlay DismissScrim, erase frame, strict teardown)" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let scope = rt.create_scope()
  let viewport = @locus.Rect::new(0.0, 0.0, 1280.0, 720.0)
  let overlay_plane = 1

  // 1. Base plane (BASE_PLANE = 0): background + editor caret + clickable base button.
  assert_eq(@locus.BASE_PLANE, 0)
  let base_layer = scene.create_node(
    visual=@locus.NodeVisual::container(),
    rect=viewport,
    scope~,
  )
  let base_button = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(30, 41, 59)),
    ),
    rect=@locus.Rect::new(100.0, 100.0, 240.0, 160.0),
    scope~,
  )
  let caret_visible = scope.with_scope(() => @delta.atom(rt, true))
  let caret = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(56, 189, 248)),
    ),
    rect=@locus.Rect::new(120.0, 120.0, 2.0, 18.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), base_layer))
  assert_true(scene.append_child(base_layer, base_button))
  assert_true(scene.append_child(base_layer, caret))
  assert_true(scene.bind_visible(caret, () => caret_visible.get(), scope~))

  // 2. Overlay plane (plane = 1): inkless DismissScrim + dropdown panel & menu item.
  let overlay_layer = scene.create_node(
    visual=@locus.NodeVisual::container(),
    rect=viewport,
    plane=Some(overlay_plane),
    scope~,
  )
  let dismiss_scrim = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::new(fill=@locus.Paint::none()),
      pointer_events=@locus.PointerEvents::Auto,
    ),
    rect=@locus.Rect::new(0.0, 0.0, 600.0, 400.0),
    scope~,
  )
  let menu_item = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(
        @locus.Color::from_rgb8(248, 250, 252),
        radii=@locus.CornerRadii::uniform(6.0),
      ),
    ),
    rect=@locus.Rect::new(110.0, 110.0, 180.0, 40.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), overlay_layer))
  assert_true(scene.append_child(overlay_layer, dismiss_scrim))
  assert_true(scene.append_child(overlay_layer, menu_item))

  // Initial commit: both planes produce balanced frames and lossless wire roundtrips.
  let dmg0 = scene.flush_frame_by_plane(viewport~)
  let base_dmg0 = dmg0.get(@locus.BASE_PLANE).unwrap_or([])
  let overlay_dmg0 = dmg0.get(overlay_plane).unwrap_or([])
  assert_false(base_dmg0.is_empty())
  assert_false(overlay_dmg0.is_empty())

  let encoder = @locus.wire_encoder(capacity=512)
  let base_frame0 = @locus.build_display_list_for_plane(
    scene,
    @locus.BASE_PLANE,
    base_dmg0,
  )
  let (overlay_frame0, overlay_stats0) = @locus.build_display_list_with_stats_for_plane(
    scene, overlay_plane, overlay_dmg0,
  )
  assert_true(base_frame0.has_ops())
  assert_true(base_frame0.is_stack_balanced())
  assert_eq(@locus.validate_stack_balance(base_frame0.ops()), Ok(()))
  assert_true(overlay_frame0.has_ops())
  assert_true(overlay_frame0.is_stack_balanced())
  assert_true(overlay_stats0.visited_nodes() > 0)
  assert_eq(
    @locus.decode_frame(encoder.encode(overlay_frame0)),
    Ok(overlay_frame0),
  )

  // 3. Simulate high-frequency 530ms base caret blink ticks: overlay must remain 100% is_noop().
  for tick = 0; tick < 6; tick = tick + 1 {
    caret_visible.set(tick % 2 != 0)
    let tick_dmg = scene.flush_frame_by_plane(viewport~)
    assert_true(tick_dmg.contains(@locus.BASE_PLANE))
    assert_false(tick_dmg.contains(overlay_plane))
    let (ov_frame, ov_stats) = @locus.build_display_list_with_stats_for_plane(
      scene,
      overlay_plane,
      tick_dmg.get(overlay_plane).unwrap_or([]),
    )
    assert_true(ov_frame.is_noop())
    assert_eq(ov_stats.visited_nodes(), 0)
  }

  // 4. Overlay hit-testing & PointerRouter routing via HitTestOptions::with_plane.
  let events : Array[String] = []
  ignore(
    router.on(
      base_button,
      @locus.PointerEventKind::Down,
      _ => events.push("base:down"),
      scope~,
    ),
  )
  ignore(
    router.on(
      menu_item,
      @locus.PointerEventKind::Enter,
      _ => events.push("menu:enter"),
      scope~,
    ),
  )
  ignore(
    router.on(
      menu_item,
      @locus.PointerEventKind::Down,
      _ => events.push("menu:down"),
      scope~,
    ),
  )
  ignore(
    router.on(
      dismiss_scrim,
      @locus.PointerEventKind::Down,
      _ => events.push("scrim:down"),
      scope~,
    ),
  )

  let pt_menu = @locus.Vec2::new(150.0, 130.0)
  let pt_scrim = @locus.Vec2::new(500.0, 350.0)
  let pt_pass_through = @locus.Vec2::new(1000.0, 600.0)

  assert_eq(
    @locus.hit_test_plane(scene, overlay_plane, pt_menu).map(r => r.target()),
    Some(menu_item),
  )
  assert_eq(
    @locus.hit_test_subtree(scene, overlay_layer, pt_scrim).map(r => r.target()),
    Some(dismiss_scrim),
  )
  assert_eq(@locus.hit_test_plane(scene, overlay_plane, pt_pass_through), None)

  let overlay_hit_opts = @locus.HitTestOptions::default().with_plane(
    Some(overlay_plane),
  )
  let d1 = router.dispatch(
    scene,
    @locus.PointerInput::down(pt_menu, pointer_id=1),
    options=overlay_hit_opts,
  )
  assert_eq(d1.target(), Some(menu_item))
  let d2 = router.dispatch(
    scene,
    @locus.PointerInput::down(pt_scrim, pointer_id=1),
    options=overlay_hit_opts,
  )
  assert_eq(d2.target(), Some(dismiss_scrim))
  // Base listener underneath was never fired when routing on overlay plane.
  assert_eq(events, ["menu:enter", "menu:down", "scrim:down"])

  // 5. Closing the last overlay nodes leaves an erase-only frame on plane 1 and noop on plane 0.
  assert_true(scene.remove_node(menu_item))
  assert_true(scene.remove_node(dismiss_scrim))
  let close_dmg = scene.flush_frame_by_plane(viewport~)
  assert_false(close_dmg.contains(@locus.BASE_PLANE))
  let erase_rects = close_dmg.get(overlay_plane).unwrap_or([])
  assert_false(erase_rects.is_empty())

  let erase_frame = @locus.build_display_list_for_plane(
    scene, overlay_plane, erase_rects,
  )
  assert_true(erase_frame.has_damage())
  assert_false(erase_frame.has_ops())
  assert_false(erase_frame.is_noop())
  let erase_wire = encoder.encode(erase_frame)
  match @locus.inspect_wire_layout(erase_wire) {
    Ok((hdr, spans)) => {
      assert_true(hdr.damage_count() > 0)
      assert_eq(hdr.command_count(), 0)
      assert_eq(spans.length(), 0)
    }
    Err(_) => fail("expected valid erase-only wire frame")
  }
  assert_eq(@locus.decode_frame(erase_wire), Ok(erase_frame))

  // Next idle frame: both planes are noop.
  let idle_dmg = scene.flush_frame_by_plane(viewport~)
  assert_true(idle_dmg.is_empty())
  assert_true(
    @locus.build_display_list_for_plane(
      scene,
      overlay_plane,
      idle_dmg.get(overlay_plane).unwrap_or([]),
    ).is_noop(),
  )

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(router.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "e2e: root facade re-exports all subtree/plane hit-test and per-plane display list entry points" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let root = scene.root()

  // Non-target plane ancestor with transform, scroll, clip, and opacity hosting plane 1 leaf.
  let container = scene.create_node(
    visual=@locus.NodeVisual::container(
      opacity=0.75,
      clip=@locus.ClipShape::rect(@locus.Rect::new(0.0, 0.0, 200.0, 200.0)),
    ),
    rect=@locus.Rect::new(40.0, 50.0, 200.0, 200.0),
    scroll_offset=@locus.Vec2::new(10.0, 20.0),
  )
  let overlay_card = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(99, 102, 241)),
    ),
    rect=@locus.Rect::new(20.0, 30.0, 80.0, 60.0),
    plane=Some(1),
  )
  assert_true(scene.append_child(root, container))
  assert_true(scene.append_child(container, overlay_card))
  let dmg = scene.flush_frame_by_plane()
  let p1_dmg = dmg.get(1).unwrap_or([])
  assert_false(p1_dmg.is_empty())

  let frame = @locus.build_display_list_for_plane(scene, 1, p1_dmg)
  let (frame_s, stats_s) = @locus.build_display_list_with_stats_for_plane(
    scene, 1, p1_dmg,
  )
  assert_eq(frame, frame_s)
  assert_true(frame.is_stack_balanced())
  assert_true(frame.has_ops())
  assert_true(stats_s.visited_nodes() > 0)

  // Card world origin: (40, 50) - (10, 20) + (20, 30) = (50, 60), size 80x60.
  let pt = @locus.Vec2::new(70.0, 80.0)
  let full = @locus.hit_test(scene, pt).unwrap()
  assert_eq(full.target(), overlay_card)
  assert_eq(full.node_path(), [root, container, overlay_card])

  assert_eq(@locus.hit_test_subtree(scene, container, pt), Some(full))
  assert_eq(
    @locus.hit_test_subtree_xy(scene, container, pt.x(), pt.y()),
    Some(full),
  )
  assert_eq(
    @locus.hit_test_subtree_with_stats(scene, container, pt).0,
    Some(full),
  )
  assert_eq(
    @locus.hit_test_subtree_xy_with_stats(scene, container, pt.x(), pt.y()).0,
    Some(full),
  )
  assert_eq(@locus.hit_test_all_subtree(scene, container, pt), [full])
  assert_eq(@locus.hit_test_xy_all_subtree(scene, container, pt.x(), pt.y()), [
    full,
  ])

  assert_eq(@locus.hit_test_plane(scene, 1, pt), Some(full))
  assert_eq(@locus.hit_test_plane_xy(scene, 1, pt.x(), pt.y()), Some(full))
  assert_eq(@locus.hit_test_plane_with_stats(scene, 1, pt).0, Some(full))
  assert_eq(
    @locus.hit_test_plane_xy_with_stats(scene, 1, pt.x(), pt.y()).0,
    Some(full),
  )
  assert_eq(@locus.hit_test_plane_all(scene, 1, pt), [full])
  assert_eq(@locus.hit_test_plane_xy_all(scene, 1, pt.x(), pt.y()), [full])
  assert_eq(@locus.hit_test_plane(scene, @locus.BASE_PLANE, pt), None)

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
