///|
test "frame: A to B to A draws A on the wire and retires only B" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let a = @locus.ShapedTextId::from_raw(42)
  let b = @locus.ShapedTextId::from_raw(43)
  let node = scene.create_node(
    visual=@locus.NodeVisual::from_text_run(
      @locus.TextRunVisual::new(@locus.Color::black()),
    ),
    rect=@locus.Rect::new(8.0, 12.0, 40.0, 16.0),
  )
  assert_true(scene.append_child(scene.root(), node))
  assert_true(scene.set_shaped_text(node, a))
  ignore(@locus.render_frame(scene))
  assert_true(scene.set_shaped_text(node, b))
  assert_true(scene.set_shaped_text(node, a))
  let frame = @locus.decode_frame(@locus.render_frame_wire(scene)).unwrap()
  let drawn = []
  for op in frame.ops() {
    if op is @locus.RenderOp::DrawTextRun(shaped_text~, ..) {
      drawn.push(shaped_text)
    }
  }
  assert_eq(drawn, [a])
  assert_eq(scene.drain_retired_shaped_texts(), [b])
  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [a])
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "frame: removing the last primitive leaves a clear-only update on both paths" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let rect = @locus.Rect::new(16.0, 8.0, 32.0, 24.0)
  for wire in [false, true] {
    let node = scene.create_node(
      rect~,
      visual=@locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(@locus.Color::black()),
      ),
    )
    assert_true(scene.append_child(scene.root(), node))
    let first = @locus.render_frame(scene)
    assert_true(first.has_damage())
    assert_true(first.has_ops())
    assert_false(first.is_noop())
    assert_true(scene.remove_node(node))
    let clear = if wire {
      let bytes = @locus.render_frame_wire(scene)
      let (header, spans) = @locus.inspect_wire_layout(bytes).unwrap()
      assert_eq(header.damage_count(), 1)
      assert_eq(header.command_count(), 0)
      assert_eq(spans.length(), 0)
      assert_eq(
        bytes.length(),
        @locus.WIRE_HEADER_BYTES + @locus.WIRE_RECT_BYTES,
      )
      @locus.decode_frame(bytes).unwrap()
    } else {
      @locus.render_frame(scene)
    }
    assert_eq(clear.damage_rects(), [rect])
    assert_true(clear.is_empty())
    assert_true(clear.has_damage())
    assert_false(clear.has_ops())
    assert_false(clear.is_noop())
    let idle = @locus.render_frame(scene)
    assert_false(idle.has_damage())
    assert_false(idle.has_ops())
    assert_true(idle.is_noop())
    let commands = @locus.DisplayFrame::from_parts([], first.ops())
    assert_false(commands.has_damage())
    assert_true(commands.has_ops())
    assert_false(commands.is_noop())
  }
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "strict diagnostics include pointer state and shaped text retained across teardown" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let scope = rt.create_scope()
  let id = @locus.ShapedTextId::from_raw(42)
  let node = scene.create_node(scope~)
  assert_true(scene.set_shaped_text(node, id))
  assert_true(router.on(node, Down, _ => (), scope~).is_valid())
  assert_true(router.set_pointer_capture(7, node))
  scope.dispose()
  let captured = router.diagnostics()
  assert_true(captured.is_clean())
  assert_false(captured.is_strictly_clean())
  assert_eq(captured.active_captures, 1)
  assert_true(router.release_pointer_capture(7))
  let tracked = router.diagnostics()
  assert_eq(tracked.active_pointers, 1)
  assert_eq(tracked.active_captures, 0)
  assert_true(tracked.is_clean())
  assert_false(tracked.is_strictly_clean())
  router.dispose()
  assert_true(router.diagnostics().is_strictly_clean())

  assert_true(scene.diagnostics().is_clean())
  assert_false(scene.diagnostics().is_strictly_clean())
  assert_true(scene.set_shaped_text(scene.root(), id))
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_true(scene.diagnostics().is_clean())
  assert_false(scene.diagnostics().is_strictly_clean())
  scene.dispose()
  let pending = scene.diagnostics()
  assert_eq(pending.active_shaped_texts, 0)
  assert_eq(pending.pending_retired_shaped_texts, 1)
  assert_true(pending.is_clean())
  assert_false(pending.is_strictly_clean())
  assert_eq(scene.drain_retired_shaped_texts(), [id])
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
