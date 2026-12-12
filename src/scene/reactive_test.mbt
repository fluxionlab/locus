///|
fn rx_solid_box(r : Int32, g : Int32, b : Int32) -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(@math.Color::from_rgb8(r, g, b)),
  )
}

///|
test "all 7 single-value reactive bindings: Atom, Computed, inline closure, QueueScheduler, short-circuit, and unbind" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let red_atom = @delta.atom(rt, 10)
  let vis_computed = @delta.computed(rt, () => {
    rx_solid_box(red_atom.get(), 20, 30)
  })
  let tx_atom = @delta.atom(rt, 10.0)
  let ty_atom = @delta.atom(rt, 20.0)
  let scale_atom = @delta.atom(rt, 1.0)
  let origin_atom = @delta.atom(rt, @math.Vec2::new(5.0, 5.0))
  let scroll_atom = @delta.atom(rt, @math.Vec2::new(0.0, 0.0))
  let visible_atom = @delta.atom(rt, true)
  let z_atom = @delta.atom(rt, 2)

  let node = scene.create_node()
  assert_true(scene.append_child(root, node))

  // Bind all 7 properties: Computed, inline derived closure, direct Atoms.
  assert_true(scene.bind_visual(node, () => vis_computed.get()))
  assert_true(
    scene.bind_local_transform(node, () => {
      let s = scale_atom.get()
      @math.Transform2D::scale(s, s)
    }),
  )
  assert_true(scene.bind_transform_origin(node, () => origin_atom.get()))
  assert_true(
    scene.bind_rect(node, () => {
      @math.Rect::new(tx_atom.get() + 5.0, ty_atom.get(), 40.0, 30.0)
    }),
  )
  assert_true(scene.bind_scroll_offset(node, () => scroll_atom.get()))
  assert_true(scene.bind_visible(node, () => visible_atom.get()))
  assert_true(scene.bind_z_index(node, () => z_atom.get()))

  assert_eq(scene.diagnostics().active_value_bindings, 7)
  assert_eq(scene.visual(node), Some(rx_solid_box(10, 20, 30)))
  assert_eq(scene.rect(node), Some(@math.Rect::new(15.0, 20.0, 40.0, 30.0)))
  assert_eq(scene.transform_origin(node), Some(@math.Vec2::new(5.0, 5.0)))
  assert_eq(scene.scroll_offset(node), Some(@math.Vec2::zero()))
  assert_eq(scene.visible(node), Some(true))
  assert_eq(scene.z_index(node), Some(2))

  let initial_dmg = scene.flush_frame()
  assert_eq(initial_dmg, [@math.Rect::new(15.0, 20.0, 40.0, 30.0)])
  assert_eq(scene.flush_frame(), [])

  // Equal-value re-writes short-circuit cleanly with zero damage.
  red_atom.set(10)
  tx_atom.set(10.0)
  z_atom.set(2)
  assert_false(scene.is_dirty())
  assert_eq(scene.flush_frame(), [])

  // Effective mutations propagate reactively across all 7 channels.
  red_atom.set(200)
  assert_eq(scene.visual(node), Some(rx_solid_box(200, 20, 30)))
  assert_eq(scene.flush_frame(), [@math.Rect::new(15.0, 20.0, 40.0, 30.0)])

  rt.batch(() => {
    tx_atom.set(100.0)
    ty_atom.set(50.0)
  })
  assert_eq(scene.rect(node), Some(@math.Rect::new(105.0, 50.0, 40.0, 30.0)))
  let move_dmg = scene.flush_frame()
  assert_true(!move_dmg.is_empty())

  scale_atom.set(2.0)
  origin_atom.set(@math.Vec2::new(0.0, 0.0))
  scroll_atom.set(@math.Vec2::new(12.0, 34.0))
  z_atom.set(9)
  assert_eq(
    scene.local_transform(node),
    Some(@math.Transform2D::scale(2.0, 2.0)),
  )
  assert_eq(scene.transform_origin(node), Some(@math.Vec2::zero()))
  assert_eq(scene.scroll_offset(node), Some(@math.Vec2::new(12.0, 34.0)))
  assert_eq(scene.z_index(node), Some(9))
  ignore(scene.flush_frame())

  visible_atom.set(false)
  assert_eq(scene.visible(node), Some(false))
  assert_false(scene.is_effectively_visible(node))
  ignore(scene.flush_frame())
  assert_eq(scene.rendered_world_aabb(node), Some(@math.Rect::empty()))

  // QueueScheduler deferred flush + unbind-before-flush cancellation.
  let queue = @delta.QueueScheduler::new()
  let q_z = @delta.atom(rt, 100)
  assert_true(scene.bind_z_index(node, () => q_z.get(), scheduler=queue))
  assert_eq(scene.z_index(node), Some(100))
  assert_eq(scene.diagnostics().active_value_bindings, 7)

  q_z.set(200)
  assert_eq(scene.z_index(node), Some(100))
  assert_true(queue.pending_count() > 0)
  queue.flush()
  assert_eq(scene.z_index(node), Some(200))

  // Unbind before queued flush: stale scheduled value must NOT overwrite.
  q_z.set(999)
  assert_true(scene.unbind_z_index(node))
  assert_false(scene.unbind_z_index(node))
  assert_eq(scene.diagnostics().active_value_bindings, 6)
  queue.flush()
  assert_eq(scene.z_index(node), Some(200))

  // Unbind remaining 6 properties.
  assert_true(scene.unbind_visual(node))
  assert_true(scene.unbind_local_transform(node))
  assert_true(scene.unbind_transform_origin(node))
  assert_true(scene.unbind_rect(node))
  assert_true(scene.unbind_scroll_offset(node))
  assert_true(scene.unbind_visible(node))
  assert_eq(scene.diagnostics().active_value_bindings, 0)

  // Post-unbind writes no longer mutate node.
  visible_atom.set(true)
  assert_eq(scene.visible(node), Some(false))

  assert_true(scene.remove_node(node))
  red_atom.dispose()
  vis_computed.dispose()
  tx_atom.dispose()
  ty_atom.dispose()
  scale_atom.dispose()
  origin_atom.dispose()
  scroll_atom.dispose()
  visible_atom.dispose()
  z_atom.dispose()
  q_z.dispose()

  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "single-value bindings: dead-scope rejection, duplicate overwrite, cross-scope & root teardown zero-leak" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let dead_scope = rt.create_scope()
  dead_scope.dispose()

  let z1 = @delta.atom(rt, 1)
  let z2 = @delta.atom(rt, 2)
  let rect_a = @delta.atom(rt, @math.Rect::new(0.0, 0.0, 20.0, 20.0))

  let n = scene.create_node()
  assert_true(scene.append_child(root, n))
  assert_true(scene.bind_z_index(n, () => z1.get()))
  assert_eq(scene.diagnostics().active_value_bindings, 1)

  // Dead scope rejection on all 7 bind_* methods must not disturb existing binding or counts.
  let scopes_before = rt.diagnostics().active_scopes
  let effects_before = rt.diagnostics().active_effects
  assert_false(
    scene.bind_visual(n, () => rx_solid_box(1, 2, 3), scope=dead_scope),
  )
  assert_false(
    scene.bind_local_transform(
      n,
      () => @math.Transform2D::identity(),
      scope=dead_scope,
    ),
  )
  assert_false(
    scene.bind_transform_origin(n, () => @math.Vec2::zero(), scope=dead_scope),
  )
  assert_false(scene.bind_rect(n, () => rect_a.get(), scope=dead_scope))
  assert_false(
    scene.bind_scroll_offset(n, () => @math.Vec2::zero(), scope=dead_scope),
  )
  assert_false(scene.bind_visible(n, () => true, scope=dead_scope))
  assert_false(scene.bind_z_index(n, () => z2.get(), scope=dead_scope))
  assert_eq(scene.z_index(n), Some(1))
  assert_eq(scene.diagnostics().active_value_bindings, 1)
  assert_eq(rt.diagnostics().active_scopes, scopes_before)
  assert_eq(rt.diagnostics().active_effects, effects_before)

  // Invalid / stale handles rejected cleanly.
  assert_false(scene.bind_z_index(@math.SceneNodeId::none(), () => z1.get()))
  assert_false(scene.unbind_z_index(@math.SceneNodeId::none()))

  // Repeated overwrite inside long-lived OwnerScope: O(1) child scope cleanup, zero accumulation.
  let long_scope = rt.create_scope()
  for i = 0; i < 30; i = i + 1 {
    let offset = i
    assert_true(
      long_scope.with_scope(() => scene.bind_z_index(n, () => z2.get() + offset)),
    )
    assert_eq(scene.diagnostics().active_value_bindings, 1)
    assert_eq(rt.diagnostics().active_scopes, 3)
    assert_eq(rt.diagnostics().active_effects, 1)
  }
  assert_eq(scene.z_index(n), Some(31))
  z1.set(999)
  assert_eq(scene.z_index(n), Some(31))
  z2.set(10)
  assert_eq(scene.z_index(n), Some(39))

  long_scope.dispose()
  assert_eq(scene.diagnostics().active_value_bindings, 0)
  assert_eq(rt.diagnostics().active_scopes, 0)
  assert_eq(rt.diagnostics().active_effects, 0)
  assert_true(scene.remove_node(n))

  // Cross-scope order A: binding scope disposed before node scope.
  let scope_node_a = rt.create_scope()
  let scope_bind_a = rt.create_scope()
  let na = scene.create_node(scope=scope_node_a)
  assert_true(scene.bind_rect(na, () => rect_a.get(), scope=scope_bind_a))
  assert_eq(scene.diagnostics().active_nodes, 1)
  assert_eq(scene.diagnostics().active_value_bindings, 1)

  scope_bind_a.dispose()
  assert_true(scene.contains(na))
  assert_eq(scene.diagnostics().active_nodes, 1)
  assert_eq(scene.diagnostics().active_value_bindings, 0)
  scope_node_a.dispose()
  assert_false(scene.contains(na))
  assert_true(scene.diagnostics().is_clean())

  // Cross-scope order B: node scope disposed before binding scope (explicit scope overrides ambient).
  let scope_node_b = rt.create_scope()
  let scope_bind_b = rt.create_scope()
  let scope_ambient = rt.create_scope()
  let nb = scene.create_node(scope=scope_node_b)
  assert_true(
    scope_ambient.with_scope(() => {
      scene.bind_rect(nb, () => rect_a.get(), scope=scope_bind_b)
    }),
  )
  // Disposing ambient scope must NOT kill explicit scope_bind_b binding.
  scope_ambient.dispose()
  assert_eq(scene.diagnostics().active_value_bindings, 1)
  // Disposing node scope must remove node AND detach bind child scope from scope_bind_b in O(1).
  scope_node_b.dispose()
  assert_false(scene.contains(nb))
  assert_eq(scene.diagnostics().active_value_bindings, 0)
  assert_eq(rt.diagnostics().active_scopes, 1) // only scope_bind_b remains alive
  scope_bind_b.dispose()
  assert_true(scene.diagnostics().is_clean())

  // Root-attached scope-owned binding auto-cleans on scope dispose.
  let root_scope = rt.create_scope()
  assert_true(
    root_scope.with_scope(() => {
      scene.bind_scroll_offset(root, () => @math.Vec2::new(3.0, 4.0))
    }),
  )
  assert_eq(scene.diagnostics().active_value_bindings, 1)
  root_scope.dispose()
  assert_eq(scene.diagnostics().active_value_bindings, 0)
  assert_true(scene.diagnostics().is_clean())

  // SceneGraph::dispose cleans root bindings too.
  assert_true(scene.bind_z_index(root, () => z1.get()))
  assert_eq(scene.diagnostics().active_value_bindings, 1)
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())

  z1.dispose()
  z2.dispose()
  rect_a.dispose()
  assert_true(rt.diagnostics().is_clean())
}

///|
test "bind_children_list: all 5 ListPatch variants preserve surviving siblings with O(|Δ|) recomputation" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let container = scene.create_node(
    rect=@math.Rect::new(0.0, 0.0, 500.0, 500.0),
  )
  assert_true(scene.append_child(root, container))

  let a = scene.create_node(
    visual=rx_solid_box(255, 0, 0),
    rect=@math.Rect::new(0.0, 0.0, 50.0, 50.0),
  )
  let b = scene.create_node(
    visual=rx_solid_box(0, 255, 0),
    rect=@math.Rect::new(20.0, 0.0, 50.0, 50.0),
  )
  let c = scene.create_node(
    visual=rx_solid_box(0, 0, 255),
    rect=@math.Rect::new(200.0, 0.0, 50.0, 50.0),
  )
  let d = scene.create_node(
    visual=rx_solid_box(255, 255, 0),
    rect=@math.Rect::new(300.0, 0.0, 50.0, 50.0),
  )
  let e = scene.create_node(
    visual=rx_solid_box(255, 0, 255),
    rect=@math.Rect::new(400.0, 0.0, 50.0, 50.0),
  )
  let pre_existing = scene.create_node(
    visual=rx_solid_box(128, 128, 128),
    rect=@math.Rect::new(0.0, 200.0, 40.0, 40.0),
  )

  // Attach ShapedTextId to verify detach NEVER destroys or retires text handles.
  let st_pre = @primitive.ShapedTextId::from_raw(101)
  let st_b = @primitive.ShapedTextId::from_raw(102)
  assert_true(scene.set_shaped_text(pre_existing, st_pre))
  assert_true(scene.set_shaped_text(b, st_b))

  // Pre-attach `a` and `pre_existing` and commit first frame.
  assert_true(scene.append_child(container, a))
  assert_true(scene.append_child(container, pre_existing))
  ignore(scene.flush_frame())

  // Initial sync: preserves `a` (zero recomputation!), detaches `pre_existing`, inserts `b` and `c`.
  let list = @delta.rx_list(rt, [a, b, c])
  assert_true(scene.bind_children_list(container, list))
  assert_eq(scene.diagnostics().active_list_bindings, 1)
  assert_eq(scene.children(container), [a, b, c])
  assert_true(scene.contains(pre_existing))
  assert_eq(scene.parent(pre_existing), None)
  assert_eq(scene.retired_shaped_text_count(), 0)
  ignore(scene.flush_frame())
  // Only newly mounted `b` and `c` were recomputed (`a` was never detached!).
  assert_eq(scene.last_flush_recomputed_nodes(), 2)

  // 1. Splice (insert): push `d` -> only `d` recomputed, `a/b/c` untouched.
  list.push(d)
  assert_eq(scene.children(container), [a, b, c, d])
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 1)

  // 1b. Splice (delete): remove `b` at index 1 -> 0 recomputed nodes, `b` detached but alive, tombstone emitted.
  ignore(list.splice(1, 1))
  assert_eq(scene.children(container), [a, c, d])
  assert_true(scene.contains(b))
  assert_eq(scene.parent(b), None)
  assert_eq(scene.retired_shaped_text_count(), 0)
  let del_dmg = scene.flush_frame()
  assert_eq(scene.last_flush_recomputed_nodes(), 0)
  assert_eq(del_dmg, [@math.Rect::new(20.0, 0.0, 50.0, 50.0)])

  // 1c. Splice (overlap delete+insert): delete `c` and re-insert `[c, b]` -> `c` stays attached, only `b` recomputed!
  ignore(list.splice(1, 1, inserted=[c, b]))
  assert_eq(scene.children(container), [a, c, b, d])
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 1)

  // 2. SetAt: same value is no-op; different value swaps only that slot.
  list.set(0, a)
  assert_eq(scene.flush_frame(), [])
  list.set(3, e)
  assert_eq(scene.children(container), [a, c, b, e])
  assert_true(scene.contains(d))
  assert_eq(scene.parent(d), None)
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 1)

  // 3. Reorder (swap + reposition): 0 detachments, 0 matrix recomputations, overlapping region damaged.
  // Bring `a` (0..50) and `b` (20..70) to swap positions.
  list.swap(0, 2)
  assert_eq(scene.children(container), [b, c, a, e])
  let swap_dmg = scene.flush_frame()
  assert_eq(scene.last_flush_recomputed_nodes(), 0)
  assert_true(!swap_dmg.is_empty())
  // Non-moved `c` (200..250) and `e` (400..450) should NOT be dirtied.
  for i = 0; i < swap_dmg.length(); i = i + 1 {
    assert_false(
      swap_dmg[i].intersects(@math.Rect::new(200.0, 0.0, 50.0, 50.0)),
    )
    assert_false(
      swap_dmg[i].intersects(@math.Rect::new(400.0, 0.0, 50.0, 50.0)),
    )
  }

  list.reposition(3, 0)
  assert_eq(scene.children(container), [e, b, c, a])
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // 4. ReplaceAll: keeps intersection (`b`, `a`) attached without transform recompute, detaches `e`, `c`, mounts `d`.
  list.replace_data([a, d, b])
  assert_eq(scene.children(container), [a, d, b])
  assert_true(scene.contains(e))
  assert_true(scene.contains(c))
  assert_eq(scene.parent(e), None)
  assert_eq(scene.parent(c), None)
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 1) // only newly mounted `d`

  // 5. Clear: detaches all children without destroying or retiring `ShapedTextId`, emits tombstones, 0 recomputed.
  list.clear()
  assert_eq(scene.children(container), [])
  assert_true(scene.contains(a))
  assert_true(scene.contains(d))
  assert_true(scene.contains(b))
  assert_eq(scene.retired_shaped_text_count(), 0)
  let clear_dmg = scene.flush_frame()
  assert_eq(scene.last_flush_recomputed_nodes(), 0)
  assert_true(!clear_dmg.is_empty())
  assert_eq(scene.subtree_world_aabb(container), Some(@math.Rect::empty()))
  assert_eq(scene.spatial_index_count(), 0)

  // Cleanup and dual diagnostics clean check.
  assert_true(scene.unbind_children_list(container))
  assert_false(scene.unbind_children_list(container))
  assert_eq(scene.diagnostics().active_list_bindings, 0)
  list.dispose()
  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts().length(), 2)
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "bind_children_list: invalid/cycle/duplicate filtering, raw index alignment, QueueScheduler, and scope teardown" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let outer = scene.create_node()
  let parent = scene.create_node()
  assert_true(scene.append_child(root, outer))
  assert_true(scene.append_child(outer, parent))

  let a = scene.create_node(
    visual=rx_solid_box(10, 20, 30),
    rect=@math.Rect::new(0.0, 0.0, 10.0, 10.0),
  )
  let b = scene.create_node(
    visual=rx_solid_box(40, 50, 60),
    rect=@math.Rect::new(20.0, 0.0, 10.0, 10.0),
  )
  let c = scene.create_node(
    visual=rx_solid_box(70, 80, 90),
    rect=@math.Rect::new(40.0, 0.0, 10.0, 10.0),
  )
  let d = scene.create_node(
    visual=rx_solid_box(100, 110, 120),
    rect=@math.Rect::new(60.0, 0.0, 10.0, 10.0),
  )
  let dead_node = scene.create_node()
  assert_true(scene.remove_node(dead_node))

  // Dead RxList & dead scope rejection.
  let dead_list : @delta.RxList[@math.SceneNodeId] = @delta.rx_list_empty(rt)
  dead_list.dispose()
  let dead_scope = rt.create_scope()
  dead_scope.dispose()

  assert_false(scene.bind_children_list(parent, dead_list))
  assert_false(scene.bind_children_list(@math.SceneNodeId::none(), dead_list))
  let live_list = @delta.rx_list(rt, [
    a,
    root,
    parent,
    outer,
    @math.SceneNodeId::none(),
    dead_node,
    a,
    b,
  ])
  assert_false(scene.bind_children_list(parent, live_list, scope=dead_scope))
  assert_eq(scene.diagnostics().active_list_bindings, 0)

  // Initial sync filters root, self-cycle, ancestor-cycle, none, dead, and duplicate `a`.
  let bind_scope = rt.create_scope()
  assert_true(scene.bind_children_list(parent, live_list, scope=bind_scope))
  assert_eq(scene.children(parent), [a, b])
  ignore(scene.flush_frame())

  // Replace raw index 4 (`none`) with `c`: exact raw-list index alignment inserts `c` between `a` and `b`.
  live_list.set(4, c)
  assert_eq(scene.children(parent), [a, c, b])
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 1) // only `c`

  // Delete raw index 0 (first `a`): duplicate `a` at raw index 6 keeps `a` attached without detaching!
  ignore(live_list.splice(0, 1))
  assert_eq(scene.children(parent), [c, a, b])
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // External remove_node(c) mid-stream followed by push(d) reconciles cleanly via children_epoch guard.
  assert_true(scene.remove_node(c))
  assert_eq(scene.children(parent), [a, b])
  live_list.push(d)
  assert_eq(scene.children(parent), [a, b, d])

  // Overwrite with QueueScheduler-driven second list inside a child scope.
  let queue = @delta.QueueScheduler::new()
  let list2 = @delta.rx_list(rt, [a, b])
  let scope2 = rt.create_scope()
  assert_true(
    scene.bind_children_list(parent, list2, scheduler=queue, scope=scope2),
  )
  assert_eq(scene.diagnostics().active_list_bindings, 1)
  assert_eq(scene.children(parent), [a, b])
  assert_eq(scene.parent(d), None)

  // Batch multiple mutations into QueueScheduler, flush once.
  list2.push(d)
  list2.swap(0, 2)
  assert_eq(scene.children(parent), [a, b]) // deferred
  queue.flush()
  assert_eq(scene.children(parent), [d, b, a])

  // Schedule another patch then dispose scope2 BEFORE flush -> stale queued patch ignored, 0 leaks.
  list2.clear()
  scope2.dispose()
  assert_eq(scene.diagnostics().active_list_bindings, 0)
  queue.flush()
  assert_eq(scene.children(parent), [d, b, a])

  bind_scope.dispose()
  live_list.dispose()
  list2.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "bind_children_list adversarial: sort_self/explicit reorder, SetAt duplicate recovery, derived filter pipeline, and disposed source cleanup" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // 1. Derived @delta.filter pipeline + reactive Container opacity inside a single OwnerScope.
  let app_scope = rt.create_scope()
  let (panel, n1, n2, n3, opacity_atom, threshold_atom) = app_scope.with_scope(() => {
    let op = @delta.atom(rt, 1.0)
    let thr = @delta.atom(rt, 1)
    let p = scene.create_node(rect=@math.Rect::new(0.0, 0.0, 300.0, 100.0))
    assert_true(scene.append_child(root, p))
    assert_true(
      scene.bind_visual(p, () => {
        @primitive.NodeVisual::container(opacity=op.get())
      }),
    )
    let c1 = scene.create_node(
      visual=rx_solid_box(10, 10, 10),
      rect=@math.Rect::new(0.0, 0.0, 40.0, 40.0),
      z_index=3,
    )
    let c2 = scene.create_node(
      visual=rx_solid_box(20, 20, 20),
      rect=@math.Rect::new(50.0, 0.0, 40.0, 40.0),
      z_index=1,
    )
    let c3 = scene.create_node(
      visual=rx_solid_box(30, 30, 30),
      rect=@math.Rect::new(100.0, 0.0, 40.0, 40.0),
      z_index=2,
    )
    let src = @delta.rx_list(rt, [c1, c2, c3])
    let filtered = @delta.filter(src, id => {
      scene.z_index(id).unwrap_or(0) >= thr.get()
    })
    assert_true(scene.bind_children_list(p, filtered))
    (p, c1, c2, c3, op, thr)
  })
  assert_eq(scene.children(panel), [n1, n2, n3])
  ignore(scene.flush_frame())

  // Reactive Container opacity change emits full subtree_world_aabb damage with 0 transform recomputes.
  opacity_atom.set(0.4)
  let op_dmg = scene.flush_frame()
  assert_eq(op_dmg, [@math.Rect::new(0.0, 0.0, 140.0, 40.0)])
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // Updating filter threshold detaches n2 while preserving n1 and n3 untouched.
  threshold_atom.set(2)
  assert_eq(scene.children(panel), [n1, n3])
  assert_true(scene.contains(n2))
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // Disposing app_scope tears down nodes, atoms, derived list, and bindings cleanly.
  app_scope.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())

  // 2. sort_self (REORDER_REPR_PERM), explicit reorder (REORDER_REPR_EXPLICIT), SetAt duplicate recovery,
  //    and source RxList disposed before unbind.
  let p2 = scene.create_node()
  assert_true(scene.append_child(root, p2))
  let x = scene.create_node(
    visual=rx_solid_box(1, 0, 0),
    rect=@math.Rect::new(0.0, 0.0, 20.0, 20.0),
    z_index=30,
  )
  let y = scene.create_node(
    visual=rx_solid_box(0, 1, 0),
    rect=@math.Rect::new(0.0, 0.0, 20.0, 20.0),
    z_index=10,
  )
  let z = scene.create_node(
    visual=rx_solid_box(0, 0, 1),
    rect=@math.Rect::new(0.0, 0.0, 20.0, 20.0),
    z_index=20,
  )
  let w = scene.create_node(
    visual=rx_solid_box(1, 1, 0),
    rect=@math.Rect::new(40.0, 0.0, 20.0, 20.0),
    z_index=5,
  )

  let list = @delta.rx_list(rt, [x, y, z])
  assert_true(scene.bind_children_list(p2, list))
  ignore(scene.flush_frame())

  // sort_self -> permutation ReorderInfo: [y(10), z(20), x(30)], 0 recomputes.
  list.sort_self((a, b) => {
    scene.z_index(a).unwrap_or(0) - scene.z_index(b).unwrap_or(0)
  })
  assert_eq(scene.children(p2), [y, z, x])
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // Explicit 3-cycle reorder -> [z, x, y], 0 recomputes.
  list.reorder([(0, 2), (1, 0), (2, 1)])
  assert_eq(scene.children(p2), [z, x, y])
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // SetAt creates duplicate [z, x, z] -> y detached, z & x survive; then SetAt(0, w) -> [w, x, z] keeps z & x alive.
  list.set(2, z)
  assert_eq(scene.children(p2), [z, x])
  assert_true(scene.contains(y))
  assert_eq(scene.parent(y), None)
  list.set(0, w)
  assert_eq(scene.children(p2), [w, x, z])
  ignore(scene.flush_frame())
  assert_eq(scene.last_flush_recomputed_nodes(), 1) // only newly mounted w

  // Dispose source RxList BEFORE removing parent -> cleanup remains completely clean.
  list.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "dispose rejects reentrant ownership during node and root cleanup, then permits graph reuse" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let owner = rt.create_scope()
  let list = @delta.rx_list_empty(rt)
  let node = scene.create_node()
  let old = @primitive.ShapedTextId::from_raw(42)
  let next = @primitive.ShapedTextId::from_raw(10)
  assert_true(scene.set_shaped_text(node, old))
  let unexpected : Array[String] = []
  let mut cleanups = 0
  let getter = fn() {
    unexpected.push("getter")
    false
  }
  let cleanup = fn() {
    cleanups += 1
    scene.dispose()
    let created = scene.create_node()
    if created.is_valid() || scene.create_node(scope=owner).is_valid() {
      unexpected.push("node")
    }
    if scene.set_shaped_text(created, next) {
      unexpected.push("node text")
    }
    if scene.set_shaped_text(root, old) {
      unexpected.push("root text")
    }
    let update = @scene.LayoutUpdate::for_node(
      root,
      @math.Rect::new(0.0, 0.0, 5.0, 5.0),
      shaped_text=next,
    )
    if scene.apply_layout_batch([update]) != 0 {
      unexpected.push("root layout")
    }
    if scene.bind_visible(root, getter) {
      unexpected.push("root binding")
    }
    if scene.bind_children_list(root, list, scope=owner) {
      unexpected.push("list binding")
    }
  }
  for target in [node, root] {
    assert_true(
      scene.bind_visible(target, () => {
        rt.on_cleanup(cleanup)
        true
      }),
    )
  }
  let before = rt.diagnostics()
  scene.dispose()
  assert_eq(cleanups, 2)
  assert_eq(unexpected, [])
  assert_eq(rt.diagnostics().created_scopes, before.created_scopes)
  assert_eq(rt.diagnostics().created_effects, before.created_effects)
  assert_eq(scene.drain_retired_shaped_texts(), [old])
  assert_true(scene.diagnostics().is_strictly_clean())

  assert_eq(scene.root(), root)
  let fresh = scene.create_node(scope=owner)
  assert_true(fresh.is_valid())
  assert_true(scene.set_shaped_text(root, next))
  assert_true(scene.bind_visible(root, () => true, scope=owner))
  assert_true(scene.bind_children_list(root, list))
  list.push(fresh)
  assert_eq(scene.children(root), [fresh])
  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [next])
  owner.dispose()
  list.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "standalone remove_node still lets cleanup create a successor and transfer text" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let id = @primitive.ShapedTextId::from_raw(10)
  let node = scene.create_node()
  assert_true(scene.set_shaped_text(node, id))
  let mut successor = @math.SceneNodeId::none()
  assert_true(
    scene.bind_visible(node, () => {
      rt.on_cleanup(() => {
        successor = scene.create_node()
        ignore(scene.set_shaped_text(successor, id))
      })
      true
    }),
  )
  assert_true(scene.remove_node(node))
  assert_true(scene.contains(successor))
  assert_eq(scene.shaped_text(successor), Some(id))
  assert_eq(scene.drain_retired_shaped_texts(), [])
  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [id])
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "dispose from an initial getter cannot write to the reusable root or retain an effect" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let bound = scene.bind_visible(root, () => {
    scene.dispose()
    false
  })
  assert_false(bound)
  assert_eq(scene.visible(root), Some(true))
  assert_eq(scene.diagnostics().active_value_bindings, 0)
  assert_eq(rt.diagnostics().active_effects, 0)
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "dispose in a getter or old cleanup preserves a new binding on the reused root" {
  for during_getter in [true, false] {
    let rt = @delta.Runtime::new()
    let scene = @scene.SceneGraph::new(rt)
    let root = scene.root()
    let owner = rt.create_scope()
    let fresh = rt.create_scope()
    let z = @delta.atom(rt, 7)
    let mut installed = false
    let reuse = fn() {
      scene.dispose()
      installed = scene.bind_z_index(root, () => z.get(), scope=fresh)
    }
    if !during_getter {
      assert_true(
        scene.bind_z_index(root, () => {
          rt.on_cleanup(reuse)
          1
        }),
      )
    }
    let mut read = false
    let bound = scene.bind_z_index(
      root,
      () => {
        read = true
        if during_getter {
          reuse()
        }
        99
      },
      scope=owner,
    )
    assert_true(installed)
    assert_eq(read, during_getter)
    assert_false(bound)
    assert_true(rt.is_scope_empty(owner.id()))
    assert_eq(scene.z_index(root), Some(7))
    assert_eq(scene.diagnostics().active_value_bindings, 1)
    assert_eq(rt.diagnostics().active_effects, 1)
    owner.dispose()
    z.set(8)
    assert_eq(scene.z_index(root), Some(8))
    fresh.dispose()
    z.dispose()
    assert_true(scene.diagnostics().is_strictly_clean())
    assert_true(rt.diagnostics().is_clean())
  }
}

///|
test "root cleanup cannot leave a stale dirty flag across graph reuse" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let mut wrote = false
  assert_true(
    scene.bind_visible(root, () => {
      rt.on_cleanup(() => wrote = scene.set_visible(root, false))
      true
    }),
  )
  scene.dispose()
  assert_true(scene.set_visible(root, true))
  assert_true(scene.set_visible(root, false))
  assert_true(scene.is_dirty())
  assert_false(wrote)
  ignore(scene.flush_frame())
  assert_false(scene.is_dirty())
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
