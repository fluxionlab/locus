///|
fn solid_box(
  r : Int32,
  g : Int32,
  b : Int32,
) -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(@math.Color::from_rgb8(r, g, b)),
  )
}

///|
test "SceneGraph root sentinel, accessors, and invalid/stale handle rejection" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  assert_true(scene.contains(root))
  assert_true(scene.diagnostics().is_clean())
  assert_eq(scene.diagnostics().active_nodes, 0)
  assert_eq(scene.parent(root), None)
  assert_eq(scene.children(root), [])
  assert_eq(scene.child_count(root), 0)
  assert_eq(scene.ancestors(root), [])
  assert_eq(scene.path_from_root(root), [root])
  assert_true(scene.is_effectively_visible(root))
  assert_false(scene.is_dirty())
  assert_eq(scene.flush_frame(), [])

  // Root cannot be removed or attached as a child.
  let box_vis = solid_box(255, 0, 0)
  let n = scene.create_node(
    visual=box_vis,
    rect=@math.Rect::new(10.0, 20.0, 30.0, 40.0),
    local_transform=@math.Transform2D::scale(2.0, 3.0),
    transform_origin=@math.Vec2::new(5.0, 6.0),
    scroll_offset=@math.Vec2::new(1.0, 2.0),
    visible=true,
    z_index=7,
  )
  assert_true(n.is_valid())
  assert_true(scene.contains(n))
  assert_eq(scene.diagnostics().active_nodes, 1)
  assert_false(scene.diagnostics().is_clean())
  assert_false(scene.remove_node(root))
  assert_false(scene.append_child(n, root))
  assert_false(scene.insert_child(n, 0, root))
  assert_false(scene.reparent(root, n))

  // Read-only accessors on live node.
  assert_eq(scene.visual(n), Some(box_vis))
  assert_eq(scene.rect(n), Some(@math.Rect::new(10.0, 20.0, 30.0, 40.0)))
  assert_eq(scene.size(n), Some(@math.Size::new(30.0, 40.0)))
  assert_eq(scene.content_size(n), Some(@math.Size::zero()))
  assert_eq(scene.first_baseline(n), None)
  assert_eq(scene.shaped_text(n), Some(@primitive.ShapedTextId::none()))
  assert_eq(scene.local_transform(n), Some(@math.Transform2D::scale(2.0, 3.0)))
  assert_eq(scene.transform_origin(n), Some(@math.Vec2::new(5.0, 6.0)))
  assert_eq(scene.scroll_offset(n), Some(@math.Vec2::new(1.0, 2.0)))
  assert_eq(scene.visible(n), Some(true))
  assert_eq(scene.z_index(n), Some(7))
  // Detached node is not effectively visible.
  assert_false(scene.is_effectively_visible(n))

  // Remove node and verify stale handle + none() rejection.
  assert_true(scene.remove_node(n))
  assert_false(scene.remove_node(n))
  assert_false(scene.contains(n))
  assert_true(scene.diagnostics().is_clean())

  let bad_handles = [@math.SceneNodeId::none(), n]
  for i = 0; i < bad_handles.length(); i = i + 1 {
    let h = bad_handles[i]
    assert_false(scene.contains(h))
    assert_eq(scene.parent(h), None)
    assert_eq(scene.children(h), [])
    assert_eq(scene.child_count(h), 0)
    assert_eq(scene.children_in_paint_order(h), [])
    assert_eq(scene.ancestors(h), [])
    assert_eq(scene.path_from_root(h), [])
    assert_eq(scene.visual(h), None)
    assert_eq(scene.rect(h), None)
    assert_eq(scene.size(h), None)
    assert_eq(scene.content_size(h), None)
    assert_eq(scene.first_baseline(h), None)
    assert_eq(scene.shaped_text(h), None)
    assert_eq(scene.local_transform(h), None)
    assert_eq(scene.transform_origin(h), None)
    assert_eq(scene.scroll_offset(h), None)
    assert_eq(scene.visible(h), None)
    assert_eq(scene.z_index(h), None)
    assert_false(scene.is_effectively_visible(h))
    assert_false(scene.set_visual(h, box_vis))
    assert_false(scene.set_rect(h, @math.Rect::new(0.0, 0.0, 1.0, 1.0)))
    assert_false(scene.set_local_transform(h, @math.Transform2D::identity()))
    assert_false(scene.set_transform_origin(h, @math.Vec2::zero()))
    assert_false(scene.set_scroll_offset(h, @math.Vec2::zero()))
    assert_false(scene.set_visible(h, false))
    assert_false(scene.set_z_index(h, 1))
    assert_false(scene.append_child(root, h))
    assert_false(scene.append_child(h, root))
    assert_false(scene.remove_child(root, h))
  }
  assert_true(rt.diagnostics().is_clean())
}

///|
test "tree topology, cycle detection, recursive remove_node, and ancestors/path_from_root" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let a = scene.create_node()
  let b = scene.create_node()
  let c = scene.create_node()
  let d = scene.create_node()

  assert_true(scene.append_child(root, a))
  assert_true(scene.append_child(a, b))
  assert_true(scene.append_child(b, c))
  // Out-of-bounds clamping on insert_child.
  assert_true(scene.insert_child(root, -5, d))
  assert_eq(scene.children(root), [d, a])
  assert_true(scene.insert_child(root, 999, d))
  assert_eq(scene.children(root), [a, d])

  // Ancestors (bottom-up, excluding self) & path_from_root (top-down, including self).
  assert_eq(scene.ancestors(c), [b, a, root])
  assert_eq(scene.path_from_root(c), [root, a, b, c])
  assert_eq(scene.ancestors(a), [root])
  assert_eq(scene.path_from_root(a), [root, a])

  // Self-cycle and ancestor-cycle rejection leaves tree completely untouched.
  assert_false(scene.append_child(a, a))
  assert_false(scene.insert_child(b, 0, b))
  assert_false(scene.reparent(c, c))
  assert_false(scene.append_child(b, a))
  assert_false(scene.append_child(c, a))
  assert_false(scene.insert_child(c, 0, a))
  assert_false(scene.reparent(a, c))
  assert_false(scene.reparent(a, b, index=0))

  assert_eq(scene.parent(a), Some(root))
  assert_eq(scene.parent(b), Some(a))
  assert_eq(scene.parent(c), Some(b))
  assert_eq(scene.children(root), [a, d])
  assert_eq(scene.children(a), [b])
  assert_eq(scene.children(b), [c])
  assert_eq(scene.children(c), [])

  // Cross-parent reparent at explicit index.
  assert_true(scene.reparent(c, root, index=1))
  assert_eq(scene.parent(c), Some(root))
  assert_eq(scene.children(root), [a, c, d])
  assert_eq(scene.children(b), [])

  // remove_child detaches without destroying slot.
  assert_true(scene.remove_child(root, c))
  assert_false(scene.remove_child(root, c))
  assert_true(scene.contains(c))
  assert_eq(scene.parent(c), None)
  assert_eq(scene.children(root), [a, d])
  assert_eq(scene.ancestors(c), [])
  assert_eq(scene.path_from_root(c), [c])

  // Re-attach c under b, then recursive remove_node(a) destroys a, b, c.
  assert_true(scene.append_child(b, c))
  assert_eq(scene.diagnostics().active_nodes, 4)
  assert_true(scene.remove_node(a))
  assert_false(scene.contains(a))
  assert_false(scene.contains(b))
  assert_false(scene.contains(c))
  assert_true(scene.contains(d))
  assert_eq(scene.children(root), [d])
  assert_eq(scene.diagnostics().active_nodes, 1)

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "stable z_index paint ordering preserves insertion order on ties" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let n0 = scene.create_node(z_index=0)
  let n1 = scene.create_node(z_index=0)
  let n2 = scene.create_node(z_index=0)
  let n3 = scene.create_node(z_index=0)
  let n4 = scene.create_node(z_index=0)
  assert_true(scene.append_child(root, n0))
  assert_true(scene.append_child(root, n1))
  assert_true(scene.append_child(root, n2))
  assert_true(scene.append_child(root, n3))
  assert_true(scene.append_child(root, n4))

  // Fast path: all equal z_index.
  assert_eq(scene.children_in_paint_order(root), [n0, n1, n2, n3, n4])

  // Mixed positive, negative, and duplicate z_index values.
  assert_true(scene.set_z_index(n0, 10))
  assert_true(scene.set_z_index(n1, -5))
  assert_true(scene.set_z_index(n2, 0))
  assert_true(scene.set_z_index(n3, -5))
  assert_true(scene.set_z_index(n4, 10))

  // Raw insertion order unchanged.
  assert_eq(scene.children(root), [n0, n1, n2, n3, n4])
  // Paint order: (-5: n1, n3), (0: n2), (10: n0, n4).
  assert_eq(scene.children_in_paint_order(root), [n1, n3, n2, n0, n4])

  // Reordering within same parent updates tie-break order stably.
  assert_true(scene.insert_child(root, 0, n4))
  assert_eq(scene.children(root), [n4, n0, n1, n2, n3])
  assert_eq(scene.children_in_paint_order(root), [n1, n3, n2, n4, n0])

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "OwnerScope explicit/ambient attachment, dead-scope rejection, and dual-path zero-leak" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 1. Dead explicit scope rejects allocation with zero active_nodes / runtime pollution.
  let dead_scope = rt.create_scope()
  dead_scope.dispose()
  assert_false(dead_scope.is_alive())
  let rejected = scene.create_node(scope=dead_scope)
  assert_true(rejected.is_none())
  assert_false(scene.contains(rejected))
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())

  // 2. Path A: Manual early remove_node inside long-lived scope detaches child scope in O(1)
  // without accumulating scopes/closures in parent scope.
  let long_scope = rt.create_scope()
  assert_eq(rt.diagnostics().active_scopes, 1)
  for _i = 0; _i < 100; _i = _i + 1 {
    let tmp = long_scope.with_scope(() => {
      scene.create_node(
        visual=solid_box(10, 20, 30),
        rect=@math.Rect::new(0.0, 0.0, 10.0, 10.0),
      )
    })
    assert_true(tmp.is_valid())
    assert_eq(rt.diagnostics().active_scopes, 2)
    assert_true(scene.remove_node(tmp))
    assert_eq(rt.diagnostics().active_scopes, 1)
    assert_eq(scene.diagnostics().active_nodes, 0)
  }
  long_scope.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())

  // 3. Path B: Disposing ambient and explicit scopes removes nodes, emits tombstones,
  // clears SpatialIndex, and shrinks surviving parent's subtree_world_aabb.
  let outer = rt.create_scope()
  let inner = outer.with_scope(() => rt.create_scope())

  let parent_box = scene.create_node(
    visual=solid_box(200, 100, 50),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
    scope=outer,
  )
  let child_box = inner.with_scope(() => {
    scene.create_node(
      visual=solid_box(50, 100, 200),
      rect=@math.Rect::new(100.0, 0.0, 50.0, 50.0),
    )
  })
  assert_true(scene.append_child(root, parent_box))
  assert_true(scene.append_child(parent_box, child_box))
  ignore(scene.flush_frame())

  assert_eq(scene.diagnostics().active_nodes, 2)
  assert_eq(scene.spatial_index_count(), 2)
  assert_eq(
    scene.subtree_world_aabb(parent_box),
    Some(@math.Rect::new(0.0, 0.0, 150.0, 50.0)),
  )

  // Disposing inner removes only child_box, emits child tombstone, and shrinks parent_box.
  inner.dispose()
  assert_false(scene.contains(child_box))
  assert_true(scene.contains(parent_box))
  assert_eq(scene.diagnostics().active_nodes, 1)
  assert_eq(scene.spatial_index_count(), 1)
  assert_eq(scene.children(parent_box), [])

  let dmg_after_inner = scene.flush_frame()
  assert_eq(dmg_after_inner, [@math.Rect::new(100.0, 0.0, 50.0, 50.0)])
  assert_eq(
    scene.subtree_world_aabb(parent_box),
    Some(@math.Rect::new(0.0, 0.0, 50.0, 50.0)),
  )

  // Disposing outer cleans parent_box and yields dual clean diagnostics.
  outer.dispose()
  assert_false(scene.contains(parent_box))
  assert_eq(scene.spatial_index_count(), 0)
  let dmg_after_outer = scene.flush_frame()
  assert_eq(dmg_after_outer, [@math.Rect::new(0.0, 0.0, 50.0, 50.0)])
  assert_eq(scene.subtree_world_aabb(root), Some(@math.Rect::empty()))
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
