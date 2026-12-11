///|
test "scene arena lifecycle, layout frame seam, and damage tracking" {
  let rt = @delta.Runtime::new()
  let scene = @locus.new_scene(rt)
  let tracker = @locus.new_damage_tracker()
  let scope = rt.create_scope()
  let red = @math.Color::from_rgba8(b'\xFF', b'\x00', b'\x00', b'\xFF')
  let mut stale = @math.SceneNodeId::new(0, 0)
  scope.with_scope(() => {
    let vis_atom = @delta.atom(
      rt,
      @primitive.NodeVisual::default_box(Solid(red)),
    )
    let node = scene.create_node(scope~)
    stale = node
    scene.bind_visual_atom(scope, node, vis_atom)
    scene.apply_layout_frame(
      node,
      @math.Rect::new(10.0, 20.0, 100.0, 40.0),
      shaped_text_id=77,
    )
    tracker.record_node_damage(scene, node)
    assert_eq(scene.shaped_text_id(node), Some(77))
    let hit = @input.hit_test_single(
      scene,
      node,
      @math.Vec2::new(50.0, 30.0),
      tracker,
    )
    assert_true(hit is Some(_))
    let frame = @display_list.encode_single_node_preview(scene, node, tracker)
    assert_eq(frame.ops.length(), 1)
    assert_eq(frame.damage, Some(@math.Rect::new(10.0, 20.0, 100.0, 40.0)))
  })
  scope.dispose()
  assert_false(scene.is_alive(stale))
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
