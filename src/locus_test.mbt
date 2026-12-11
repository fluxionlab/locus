///|
test "disjoint 4K damage regions, ghost-free move & unmount damage, W_self vs W_children scroll clip, and BoxNone hit-test" {
  let rt = @delta.Runtime::new()
  let scene = @locus.new_scene(rt)
  let tracker = @locus.new_damage_tracker()
  let red = @locus.Color::from_rgba8(b'\xFF', b'\x00', b'\x00', b'\xFF')
  let blue = @locus.Color::from_rgba8(b'\x00', b'\x00', b'\xFF', b'\xFF')
  let root_scope = rt.create_scope()
  root_scope.with_scope(() => {
    // 1. Scroll ClipGroup at (100, 50, 200, 100) scrolled down by 40px
    let clip_vis : @locus.NodeVisual = {
      ..@locus.NodeVisual::default_box(None),
      kind: ClipGroup(radii=@locus.CornerRadii::zero()),
      pointer_events: BoxNone,
    }
    let scroller = scene.create_node(
      rect=@locus.Rect::new(100.0, 50.0, 200.0, 100.0),
      visual=clip_vis,
    )
    scene.set_scroll_offset(scroller, @locus.Vec2::new(0.0, 40.0))

    let hovered = @delta.atom(rt, false)
    let derived_vis = @delta.computed(rt, () => {
      let c = if hovered.get() { blue } else { red }
      @locus.NodeVisual::default_box(Solid(c))
    })
    let child_scope = rt.create_scope()
    let mut card = @locus.SceneNodeId::none()
    child_scope.with_scope(() => {
      card = scene.create_node()
      scene.append_child(scroller, card)
      scene.bind_visual(card, () => derived_vis.get())
      // Unscrolled layout rect (10, 60, 80, 30) -> scrolled world pos (110, 70, 80, 30)
      scene.apply_layout_scalars(card, 10.0, 60.0, 80.0, 30.0, shaped_text_id=9)
    })

    // Distant spinner at bottom-right of 4K screen (3800, 2100, 16, 16)
    let spinner = scene.create_node(
      rect=@locus.Rect::new(3800.0, 2100.0, 16.0, 16.0),
      visual=@locus.NodeVisual::default_box(Solid(red)),
    )
    ignore(spinner)

    // First frame commit: two far-apart rects MUST stay disjoint (not 4K full-screen!)
    let d1 = tracker.sync_and_flush(scene)
    assert_eq(d1.length(), 2)

    // Static frame: zero mutations -> empty damage list & skipped display list!
    let static_frame = @locus.build_display_list(scene, scroller, tracker)
    assert_true(static_frame.damage_rects.is_empty())
    assert_true(static_frame.ops.is_empty())

    // Hit-test inside scrolled card at world (120, 80) -> local (10, 10);
    // miss on scroller background at (250, 80) because scroller has `BoxNone`!
    let hits = @locus.hit_test(scene, scroller, @locus.Vec2::new(120.0, 80.0))
    assert_eq(hits.length(), 2)
    assert_eq(hits[0].node, card)
    assert_eq(hits[0].local_point, @locus.Vec2::new(10.0, 10.0))
    let bg_hits = @locus.hit_test(
      scene,
      scroller,
      @locus.Vec2::new(250.0, 80.0),
    )
    assert_true(bg_hits.is_empty())

    // Move `card` far away within scroller: BOTH old world AABB (110, 70, 80, 30)
    // and new world AABB (200, 110, 80, 30) must be emitted as damaged!
    scene.apply_layout_scalars(card, 100.0, 100.0, 80.0, 30.0)
    let move_damage = tracker.sync_and_flush(scene)
    assert_eq(move_damage.length(), 2)

    // Disposing `child_scope` unmounts `card`: must emit `card`'s last-rendered
    // world AABB as tombstone damage so no ghost pixels remain on screen!
    child_scope.dispose()
    assert_false(scene.is_alive(card))
    let unmount_damage = tracker.sync_and_flush(scene)
    assert_eq(unmount_damage, [@locus.Rect::new(200.0, 110.0, 80.0, 30.0)])
  })
  root_scope.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
