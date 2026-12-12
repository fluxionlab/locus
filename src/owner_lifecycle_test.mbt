///|
/// Exercise every explicit registration before comparing diagnostics. The full
/// runtime snapshot includes created_scopes and created_effects, so even a
/// short-lived allocation followed by immediate disposal fails this check.
fn assert_owner_rejected(
  scene : @locus.SceneGraph,
  router : @locus.PointerRouter,
  children : @delta.RxList[@locus.SceneNodeId],
  scope : @delta.OwnerScope,
) -> Unit raise {
  let rt = scene.runtime()
  let root = scene.root()
  let delta_before = rt.diagnostics()
  let scene_before = scene.diagnostics()
  let router_before = router.diagnostics()
  let previous_children = scene.children(root)
  let mut reads = 0
  let node = scene.create_node(scope~)
  let value = scene.bind_visible(
    root,
    () => {
      reads += 1
      false
    },
    scope~,
  )
  let list = scene.bind_children_list(root, children, scope~)
  let listener = router.on(root, Down, _ => (), scope~)
  assert_eq(
    (node.is_valid(), value, list, listener.is_valid()),
    (false, false, false, false),
  )
  assert_eq(reads, 0)
  assert_eq(scene.children(root), previous_children)
  assert_eq(scene.diagnostics(), scene_before)
  assert_eq(router.diagnostics(), router_before)
  assert_eq(rt.diagnostics(), delta_before)
}

///|
test "owner: cleanup cannot register under a still-live disposing sibling or replace existing bindings" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let root = scene.root()
  let existing = rt.create_scope()
  let a = scene.create_node(scope=existing)
  let b = scene.create_node(scope=existing)
  let visible = @delta.atom(rt, true)
  let original = @delta.rx_list(rt, [a])
  let replacement = @delta.rx_list(rt, [b])
  assert_true(scene.bind_visible(root, () => visible.get(), scope=existing))
  assert_true(scene.bind_children_list(root, original, scope=existing))

  let parent = rt.create_scope()
  let earlier = parent.with_scope(() => rt.create_scope())
  let last = parent.with_scope(() => rt.create_scope())
  let mut saw_live_sibling = false
  let mut failure : Error? = None
  last.on_cleanup(() => {
    saw_live_sibling = earlier.is_alive()
    parent.dispose()
    try {
      assert_owner_rejected(scene, router, replacement, earlier)
      assert_owner_rejected(scene, router, replacement, last)
    } catch {
      err => failure = Some(err)
    }
  })
  parent.dispose()
  assert_true(saw_live_sibling)
  if failure is Some(err) {
    raise err
  }
  assert_eq(scene.visible(root), Some(true))
  assert_eq(scene.children(root), [a])
  visible.set(false)
  original.set(0, b)
  assert_eq(scene.visible(root), Some(false))
  assert_eq(scene.children(root), [b])
  existing.dispose()
  visible.dispose()
  original.dispose()
  replacement.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(router.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "owner: dead and stale explicit registrations cannot fall back to an ambient owner" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let children = @delta.rx_list_empty(rt)
  let ambient = rt.create_scope()
  let dead = rt.create_scope()
  dead.dispose()
  ambient.with_scope(() => {
    assert_owner_rejected(scene, router, children, dead)
    let recycled = rt.create_detached_scope()
    assert_eq(recycled.id().index(), dead.id().index())
    assert_not_eq(recycled.id().gen(), dead.id().gen())
    assert_owner_rejected(scene, router, children, dead)
    assert_true(rt.is_scope_empty(recycled.id()))
    recycled.dispose()
  })
  assert_true(rt.is_scope_empty(ambient.id()))
  ambient.dispose()
  children.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(router.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "owner: foreign runtime with a matching scope id is rejected without touching either runtime" {
  let rt = @delta.Runtime::new()
  let other = @delta.Runtime::new()
  let ambient = rt.create_scope()
  let foreign = other.create_scope()
  assert_eq(ambient.id(), foreign.id())
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let children = @delta.rx_list_empty(rt)
  let before = other.diagnostics()
  ambient.with_scope(() => {
    assert_owner_rejected(scene, router, children, foreign)
  })
  assert_eq(other.diagnostics(), before)
  assert_true(rt.is_scope_empty(ambient.id()))
  foreign.dispose()
  ambient.dispose()
  children.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(router.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
  assert_true(other.diagnostics().is_clean())
}

///|
test "owner: reentrant cleanup during replacement can dispose the incoming owner before the getter runs" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let owner = rt.create_scope()
  let root = scene.root()
  assert_true(
    scene.bind_visible(root, () => {
      rt.on_cleanup(() => owner.dispose())
      true
    }),
  )
  let mut reads = 0
  let effects = rt.diagnostics().created_effects
  assert_false(
    scene.bind_visible(
      root,
      () => {
        reads += 1
        false
      },
      scope=owner,
    ),
  )
  assert_eq(reads, 0)
  assert_eq(rt.diagnostics().created_effects, effects)
  assert_eq(scene.visible(root), Some(true))
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "owner: paused implicit children stay detached while explicit children follow their owner" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let owner = rt.create_scope()
  let children = @delta.rx_list_empty(rt)
  let (implicit, explicit) = owner.with_scope(() => {
    rt.pause_collect_child()
    defer rt.resume_collect_child()
    let implicit = scene.create_node()
    let explicit = scene.create_node(scope=owner)
    assert_true(scene.bind_visible(implicit, () => false))
    assert_true(scene.bind_children_list(implicit, children))
    assert_true(router.on(implicit, Down, _ => ()).is_valid())
    assert_true(scene.bind_visible(explicit, () => false, scope=owner))
    assert_true(scene.bind_children_list(explicit, children, scope=owner))
    assert_true(router.on(explicit, Down, _ => (), scope=owner).is_valid())
    (implicit, explicit)
  })
  owner.dispose()
  assert_true(scene.contains(implicit))
  assert_false(scene.contains(explicit))
  assert_eq(scene.diagnostics().active_value_bindings, 1)
  assert_eq(scene.diagnostics().active_list_bindings, 1)
  assert_eq(router.diagnostics().active_listeners, 1)
  assert_eq(router.diagnostics().active_listener_scopes, 1)
  assert_true(scene.remove_node(implicit))
  router.dispose()
  children.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(router.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "owner: cleanup of a binding installed by a reentrant getter cannot strand the outer binding" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let owner = rt.create_scope()
  let other = rt.create_scope()
  let node = scene.create_node()
  let mut nested = false
  let bound = scene.bind_visible(
    node,
    () => {
      nested = scene.bind_visible(
        node,
        () => {
          rt.on_cleanup(() => owner.dispose())
          true
        },
        scope=other,
      )
      false
    },
    scope=owner,
  )
  assert_true(nested)
  assert_false(owner.is_alive())
  assert_false(bound)
  assert_eq(scene.diagnostics().active_value_bindings, 0)
  other.dispose()
  assert_true(scene.remove_node(node))
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
