///|
fn plane_solid_box(r : Int32, g : Int32, b : Int32) -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(@math.Color::from_rgb8(r, g, b)),
  )
}

///|
fn plane_inkless_scrim() -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::new(fill=@primitive.Paint::none()),
  )
}

///|
fn plane_damage_covers(damage : Array[@math.Rect], target : @math.Rect) -> Bool {
  if target.is_empty() {
    return true
  }
  for i = 0; i < damage.length(); i = i + 1 {
    if damage[i].contains_rect(target) {
      return true
    }
  }
  false
}

///|
test "REQ-01: plane inheritance, overrides, root fallback, create_node, bind_plane, and invalid handles" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  assert_eq(@scene.BASE_PLANE, 0)
  assert_eq(scene.plane_override(root), None)
  assert_eq(scene.effective_plane(root), Some(0))
  assert_false(scene.is_dirty())

  // Multi-level inheritance: root(0) -> a(Some(1)) -> b(None -> 1) -> c(Some(3)) -> d(None -> 3).
  let a = scene.create_node(
    visual=plane_solid_box(200, 50, 50),
    rect=@math.Rect::new(0.0, 0.0, 40.0, 40.0),
    plane=Some(1),
  )
  let b = scene.create_node(
    visual=plane_solid_box(50, 200, 50),
    rect=@math.Rect::new(10.0, 10.0, 30.0, 30.0),
  )
  let c = scene.create_node(
    visual=plane_solid_box(50, 50, 200),
    rect=@math.Rect::new(5.0, 5.0, 20.0, 20.0),
    plane=Some(3),
  )
  let d = scene.create_node(
    visual=plane_solid_box(200, 200, 50),
    rect=@math.Rect::new(2.0, 2.0, 10.0, 10.0),
  )

  // Detached nodes before attachment.
  assert_eq(scene.plane_override(a), Some(1))
  assert_eq(scene.effective_plane(a), Some(1))
  assert_eq(scene.plane_override(b), None)
  assert_eq(scene.effective_plane(b), Some(0))

  assert_true(scene.append_child(root, a))
  assert_true(scene.append_child(a, b))
  assert_true(scene.append_child(b, c))
  assert_true(scene.append_child(c, d))

  // Unflushed live inheritance queries must already reflect exact planes.
  assert_eq(scene.effective_plane(a), Some(1))
  assert_eq(scene.effective_plane(b), Some(1))
  assert_eq(scene.effective_plane(c), Some(3))
  assert_eq(scene.effective_plane(d), Some(3))
  assert_true(scene.has_dirty_plane(a))

  let dmg = scene.flush_frame_by_plane()
  assert_eq(dmg.get(0), None)
  assert_true(dmg.get(1) is Some(_))
  assert_true(dmg.get(3) is Some(_))
  assert_false(scene.has_dirty_plane(a))
  assert_false(scene.is_dirty())

  // Equality short-circuit must not mark dirty.
  assert_true(scene.set_plane(a, Some(1)))
  assert_true(scene.set_plane(b, None))
  assert_false(scene.is_dirty())

  // Root override and fallback to BASE_PLANE.
  let root_child = scene.create_node(
    visual=plane_solid_box(10, 10, 10),
    rect=@math.Rect::new(100.0, 100.0, 20.0, 20.0),
  )
  assert_true(scene.append_child(root, root_child))
  ignore(scene.flush_frame_by_plane())
  assert_eq(scene.effective_plane(root_child), Some(0))

  assert_true(scene.set_plane(root, Some(2)))
  assert_eq(scene.plane_override(root), Some(2))
  assert_eq(scene.effective_plane(root), Some(2))
  assert_eq(scene.effective_plane(root_child), Some(2))
  // Overridden branch a(1) is unaffected by root's override.
  assert_eq(scene.effective_plane(a), Some(1))
  assert_eq(scene.effective_plane(b), Some(1))
  let root_move = scene.flush_frame_by_plane()
  assert_true(
    plane_damage_covers(
      root_move.get(0).unwrap_or([]),
      @math.Rect::new(100.0, 100.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      root_move.get(2).unwrap_or([]),
      @math.Rect::new(100.0, 100.0, 20.0, 20.0),
    ),
  )
  assert_eq(root_move.get(1), None)

  assert_true(scene.set_plane(root, None))
  assert_eq(scene.effective_plane(root), Some(0))
  assert_eq(scene.effective_plane(root_child), Some(0))
  ignore(scene.flush_frame_by_plane())

  // Clearing override on c makes c and d inherit b's effective plane (1).
  assert_true(scene.set_plane(c, None))
  assert_eq(scene.plane_override(c), None)
  assert_eq(scene.effective_plane(c), Some(1))
  assert_eq(scene.effective_plane(d), Some(1))
  ignore(scene.flush_frame_by_plane())

  // Detaching b before flush makes b/c/d live-resolve to BASE_PLANE (0).
  assert_true(scene.remove_child(a, b))
  assert_eq(scene.effective_plane(b), Some(0))
  assert_eq(scene.effective_plane(c), Some(0))
  assert_eq(scene.effective_plane(d), Some(0))
  ignore(scene.flush_frame_by_plane())

  // Reactive bind_plane / unbind_plane and scope cleanup.
  let owner = rt.create_scope()
  let plane_atom : @delta.Atom[Int32?] = @delta.atom(rt, Some(4))
  assert_true(scene.bind_plane(root_child, () => plane_atom.get(), scope=owner))
  assert_eq(scene.plane_override(root_child), Some(4))
  assert_eq(scene.effective_plane(root_child), Some(4))
  let bind_dmg1 = scene.flush_frame_by_plane()
  assert_true(
    plane_damage_covers(
      bind_dmg1.get(0).unwrap_or([]),
      @math.Rect::new(100.0, 100.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      bind_dmg1.get(4).unwrap_or([]),
      @math.Rect::new(100.0, 100.0, 20.0, 20.0),
    ),
  )

  plane_atom.set(None)
  assert_eq(scene.plane_override(root_child), None)
  assert_eq(scene.effective_plane(root_child), Some(0))
  let bind_dmg2 = scene.flush_frame_by_plane()
  assert_true(
    plane_damage_covers(
      bind_dmg2.get(4).unwrap_or([]),
      @math.Rect::new(100.0, 100.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      bind_dmg2.get(0).unwrap_or([]),
      @math.Rect::new(100.0, 100.0, 20.0, 20.0),
    ),
  )

  assert_true(scene.unbind_plane(root_child))
  assert_false(scene.unbind_plane(root_child))
  plane_atom.set(Some(9))
  assert_eq(scene.plane_override(root_child), None)
  owner.dispose()
  plane_atom.dispose()

  // Invalid / removed handles return safely without crashing.
  let stale = scene.create_node(plane=Some(5))
  assert_true(scene.remove_node(stale))
  let none_id = @math.SceneNodeId::none()
  for bad in [none_id, stale] {
    assert_false(scene.set_plane(bad, Some(1)))
    assert_eq(scene.plane_override(bad), None)
    assert_eq(scene.effective_plane(bad), None)
    assert_false(scene.subtree_may_contain_plane(bad, 0))
    assert_false(scene.subtree_may_contain_plane(bad, 5))
    assert_false(scene.has_dirty_plane(bad))
    assert_false(scene.bind_plane(bad, () => Some(1)))
    assert_false(scene.unbind_plane(bad))
  }

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-02 & L-01/L-02: subtree_plane_mask exact bits, overflow planes, dirty-state no false negatives, and inkless propagation" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // L-01: Detached subtree with overridden descendant mounted under overridden parent.
  let host = scene.create_node(plane=Some(2))
  assert_true(scene.append_child(root, host))
  ignore(scene.flush_frame_by_plane())
  assert_true(scene.subtree_may_contain_plane(root, 2))
  assert_false(scene.subtree_may_contain_plane(root, 5))

  let sub = scene.create_node() // plane_override = None
  let sub_leaf = scene.create_node(plane=Some(5))
  let sub_inherit = scene.create_node()
  assert_true(scene.append_child(sub, sub_leaf))
  assert_true(scene.append_child(sub, sub_inherit))
  assert_true(scene.append_child(host, sub))

  // BEFORE flush: both descendant override (5) and newly inherited (2) must be visible immediately!
  assert_true(scene.has_dirty_plane(sub))
  assert_true(scene.subtree_may_contain_plane(root, 5))
  assert_true(scene.subtree_may_contain_plane(host, 5))
  assert_true(scene.subtree_may_contain_plane(sub, 5))
  assert_true(scene.subtree_may_contain_plane(sub, 2))
  assert_true(scene.subtree_may_contain_plane(sub_inherit, 2))
  assert_false(scene.subtree_may_contain_plane(sub_leaf, 2))

  ignore(scene.flush_frame_by_plane())
  // After flush, stale bit 0 from detached sub/sub_inherit must have shrunk away!
  assert_false(scene.subtree_may_contain_plane(host, 0))
  assert_false(scene.subtree_may_contain_plane(sub, 0))
  assert_true(scene.subtree_may_contain_plane(sub, 2))
  assert_true(scene.subtree_may_contain_plane(sub, 5))

  // L-01: set_plane(id, None) ORs inherited plane bit upward immediately before flush.
  assert_true(scene.set_plane(sub_leaf, Some(62)))
  ignore(scene.flush_frame_by_plane())
  assert_true(scene.subtree_may_contain_plane(root, 62))
  assert_false(scene.subtree_may_contain_plane(root, 5))

  assert_true(scene.set_plane(sub_leaf, None))
  // Immediately before flush, sub_leaf inherits 2.
  assert_eq(scene.effective_plane(sub_leaf), Some(2))
  assert_true(scene.subtree_may_contain_plane(sub_leaf, 2))
  ignore(scene.flush_frame_by_plane())
  assert_false(scene.subtree_may_contain_plane(root, 62))
  assert_false(scene.subtree_may_contain_plane(sub_leaf, 62))

  // L-02: Inkless DismissScrim (empty AABB) plane changes & removal must still propagate & shrink mask!
  let scrim_wrap = scene.create_node() // container, empty AABB
  let scrim = scene.create_node(
    visual=plane_inkless_scrim(),
    rect=@math.Rect::new(0.0, 0.0, 800.0, 600.0),
    plane=Some(1),
  )
  assert_true(scene.append_child(root, scrim_wrap))
  assert_true(scene.append_child(scrim_wrap, scrim))
  ignore(scene.flush_frame_by_plane())
  assert_eq(scene.rendered_world_aabb(scrim), Some(@math.Rect::empty()))
  assert_eq(scene.subtree_world_aabb(scrim_wrap), Some(@math.Rect::empty()))
  assert_true(scene.subtree_may_contain_plane(root, 1))
  assert_true(scene.subtree_may_contain_plane(scrim_wrap, 1))

  // Change inkless scrim from plane 1 -> plane 7 -> flush -> bit 1 must shrink to false!
  assert_true(scene.set_plane(scrim, Some(7)))
  assert_true(scene.subtree_may_contain_plane(root, 7))
  ignore(scene.flush_frame_by_plane())
  assert_false(scene.subtree_may_contain_plane(root, 1))
  assert_false(scene.subtree_may_contain_plane(scrim_wrap, 1))
  assert_true(scene.subtree_may_contain_plane(root, 7))
  assert_true(scene.subtree_may_contain_plane(scrim_wrap, 7))

  // Remove inkless scrim -> bit 7 must shrink to false!
  assert_true(scene.remove_node(scrim))
  ignore(scene.flush_frame_by_plane())
  assert_false(scene.subtree_may_contain_plane(scrim_wrap, 7))
  assert_false(scene.subtree_may_contain_plane(root, 7))

  // Overflow planes (< 0 and >= 63): mapped to bit 63, zero false negatives, isolated from base branch.
  let base_branch = scene.create_node()
  let overflow_branch = scene.create_node()
  let neg_node = scene.create_node(plane=Some(-1))
  let high_node = scene.create_node(plane=Some(63))
  let huge_node = scene.create_node(plane=Some(1000))
  assert_true(scene.append_child(root, base_branch))
  assert_true(scene.append_child(root, overflow_branch))
  assert_true(scene.append_child(overflow_branch, neg_node))
  assert_true(scene.append_child(overflow_branch, high_node))
  assert_true(scene.append_child(overflow_branch, huge_node))
  ignore(scene.flush_frame_by_plane())

  assert_false(scene.subtree_may_contain_plane(base_branch, -1))
  assert_false(scene.subtree_may_contain_plane(base_branch, 63))
  assert_false(scene.subtree_may_contain_plane(base_branch, 1000))
  assert_true(scene.subtree_may_contain_plane(overflow_branch, -1))
  assert_true(scene.subtree_may_contain_plane(overflow_branch, 63))
  assert_true(scene.subtree_may_contain_plane(overflow_branch, 1000))
  assert_true(scene.subtree_may_contain_plane(root, -1))
  assert_true(scene.subtree_may_contain_plane(root, 1000))

  // Mid-frame transient plane 11 -> reverted to 2 before flush -> bit 11 must shrink cleanly.
  assert_true(scene.set_plane(host, Some(11)))
  assert_true(scene.subtree_may_contain_plane(root, 11))
  assert_true(scene.set_plane(host, Some(2)))
  ignore(scene.flush_frame_by_plane())
  assert_false(scene.subtree_may_contain_plane(root, 11))
  assert_true(scene.subtree_may_contain_plane(root, 2))

  // Removing all overflow nodes shrinks bit 63 away from root.
  assert_true(scene.remove_node(overflow_branch))
  ignore(scene.flush_frame_by_plane())
  assert_false(scene.subtree_may_contain_plane(root, -1))
  assert_false(scene.subtree_may_contain_plane(root, 63))
  assert_false(scene.subtree_may_contain_plane(root, 1000))

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-02 & REQ-03 & R-02: 10,000 base nodes + 5 overlay nodes zero cross-plane pollution and O(1) pruning" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let base_container = scene.create_node()
  let overlay_container = scene.create_node(plane=Some(1))
  assert_true(scene.append_child(root, base_container))
  assert_true(scene.append_child(root, overlay_container))

  let base_nodes : Array[@math.SceneNodeId] = Array(capacity=10000)
  for i = 0; i < 10000; i = i + 1 {
    let x = (i % 100).to_double() * 10.0
    let y = (i / 100).to_double() * 10.0
    let n = scene.create_node(
      visual=plane_solid_box(80, 80, 80),
      rect=@math.Rect::new(x, y, 8.0, 8.0),
    )
    assert_true(scene.append_child(base_container, n))
    base_nodes.push(n)
  }

  let overlay_nodes : Array[@math.SceneNodeId] = Array(capacity=5)
  for i = 0; i < 5; i = i + 1 {
    let n = scene.create_node(
      visual=plane_solid_box(240, 200, 40),
      rect=@math.Rect::new(50.0 + i.to_double() * 30.0, 50.0, 20.0, 20.0),
    )
    assert_true(scene.append_child(overlay_container, n))
    overlay_nodes.push(n)
  }

  let init_dmg = scene.flush_frame_by_plane()
  assert_true(init_dmg.get(0) is Some(_))
  assert_true(init_dmg.get(1) is Some(_))

  // Subtree plane summary: base_container can be skipped in O(1) for plane 1.
  assert_false(scene.subtree_may_contain_plane(base_container, 1))
  assert_true(scene.subtree_may_contain_plane(base_container, 0))
  assert_true(scene.subtree_may_contain_plane(overlay_container, 1))
  assert_false(scene.subtree_may_contain_plane(overlay_container, 0))
  assert_true(scene.subtree_may_contain_plane(root, 0))
  assert_true(scene.subtree_may_contain_plane(root, 1))

  // Mutate a base node (e.g. blinking cursor): plane 1 damage MUST be strictly absent!
  assert_true(
    scene.set_visual(base_nodes[4242], plane_solid_box(255, 255, 255)),
  )
  let base_tick = scene.flush_frame_by_plane()
  assert_true(base_tick.get(0) is Some(_))
  assert_eq(base_tick.get(1), None)
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // Mutate an overlay node: plane 0 damage MUST be strictly absent and only 1 node recomputed!
  assert_true(
    scene.set_rect(overlay_nodes[2], @math.Rect::new(200.0, 120.0, 25.0, 25.0)),
  )
  let overlay_tick = scene.flush_frame_by_plane()
  assert_eq(overlay_tick.get(0), None)
  let ov_rects = overlay_tick.get(1).unwrap_or([])
  assert_true(
    plane_damage_covers(ov_rects, @math.Rect::new(110.0, 50.0, 20.0, 20.0)),
  )
  assert_true(
    plane_damage_covers(ov_rects, @math.Rect::new(200.0, 120.0, 25.0, 25.0)),
  )
  assert_eq(scene.last_flush_recomputed_nodes(), 1)

  // Dirty-state: adding a 6th overlay node (unflushed) still prunes base_container in O(1).
  let extra_ov = scene.create_node(
    visual=plane_solid_box(20, 200, 200),
    rect=@math.Rect::new(300.0, 300.0, 20.0, 20.0),
  )
  assert_true(scene.append_child(overlay_container, extra_ov))
  assert_false(scene.subtree_may_contain_plane(base_container, 1))
  assert_true(scene.subtree_may_contain_plane(overlay_container, 1))
  let add_ov_dmg = scene.flush_frame_by_plane()
  assert_eq(add_ov_dmg.get(0), None)
  assert_true(
    plane_damage_covers(
      add_ov_dmg.get(1).unwrap_or([]),
      @math.Rect::new(300.0, 300.0, 20.0, 20.0),
    ),
  )

  // Static frame returns empty Map.
  assert_false(scene.is_dirty())
  assert_true(scene.flush_frame_by_plane().is_empty())

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-03 & R-01 & L-03: pure plane switch, intra-frame thrashing, reparent, last-overlay removal tombstones" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let r_box = @math.Rect::new(20.0, 30.0, 60.0, 40.0)
  let n = scene.create_node(visual=plane_solid_box(220, 40, 40), rect=r_box)
  assert_true(scene.append_child(root, n))
  ignore(scene.flush_frame_by_plane())

  // L-03: Pure plane switch (same rect, same visual): tombstone on plane 0, dirty rect on plane 1.
  assert_true(scene.set_plane(n, Some(1)))
  let switch_dmg = scene.flush_frame_by_plane()
  assert_true(plane_damage_covers(switch_dmg.get(0).unwrap_or([]), r_box))
  assert_true(plane_damage_covers(switch_dmg.get(1).unwrap_or([]), r_box))
  assert_eq(switch_dmg.length(), 2)

  // Intra-frame thrashing: 1 -> 2 -> 3 before flush -> tombstone on committed plane 1, dirty on 3, ZERO on 2!
  assert_true(scene.set_plane(n, Some(2)))
  assert_true(scene.set_plane(n, Some(3)))
  let thrash_dmg = scene.flush_frame_by_plane()
  assert_true(plane_damage_covers(thrash_dmg.get(1).unwrap_or([]), r_box))
  assert_eq(thrash_dmg.get(2), None)
  assert_true(plane_damage_covers(thrash_dmg.get(3).unwrap_or([]), r_box))

  // Intra-frame round-trip: 3 -> 5 -> 3 (no move) -> ZERO damage on any plane!
  assert_true(scene.set_plane(n, Some(5)))
  assert_true(scene.set_plane(n, Some(3)))
  let roundtrip_dmg = scene.flush_frame_by_plane()
  assert_true(roundtrip_dmg.is_empty())
  assert_false(scene.subtree_may_contain_plane(root, 5))

  // Intra-frame plane switch then remove_node: tombstone MUST go to committed plane 3, ZERO on 4!
  assert_true(scene.set_plane(n, Some(4)))
  assert_true(scene.remove_node(n))
  let rm_dmg = scene.flush_frame_by_plane()
  assert_true(plane_damage_covers(rm_dmg.get(3).unwrap_or([]), r_box))
  assert_eq(rm_dmg.get(4), None)
  assert_eq(rm_dmg.get(0), None)
  assert_false(scene.subtree_may_contain_plane(root, 3))
  assert_false(scene.subtree_may_contain_plane(root, 4))

  // Intra-frame plane switch then remove_child (detach) -> tombstone MUST go to committed plane!
  let m_rect = @math.Rect::new(10.0, 10.0, 50.0, 50.0)
  let m = scene.create_node(
    visual=plane_solid_box(40, 180, 40),
    rect=m_rect,
    plane=Some(1),
  )
  assert_true(scene.append_child(root, m))
  ignore(scene.flush_frame_by_plane())
  assert_true(scene.remove_child(root, m))
  assert_true(scene.set_plane(m, Some(6)))
  let detach_dmg = scene.flush_frame_by_plane()
  assert_true(plane_damage_covers(detach_dmg.get(1).unwrap_or([]), m_rect))
  assert_eq(detach_dmg.get(6), None)
  assert_eq(detach_dmg.get(0), None)
  assert_false(scene.subtree_may_contain_plane(root, 1))

  // Deep subtree reparent: p0(0) -> a(None) -> b(None) -> c(Some(2)) moved to p1(Some(1)).
  let p0 = scene.create_node()
  let p1 = scene.create_node(plane=Some(1))
  let a = scene.create_node(
    visual=plane_solid_box(200, 10, 10),
    rect=@math.Rect::new(0.0, 0.0, 20.0, 20.0),
  )
  let b = scene.create_node(
    visual=plane_solid_box(10, 200, 10),
    rect=@math.Rect::new(30.0, 0.0, 20.0, 20.0),
  )
  let c = scene.create_node(
    visual=plane_solid_box(10, 10, 200),
    rect=@math.Rect::new(60.0, 0.0, 20.0, 20.0),
    plane=Some(2),
  )
  assert_true(scene.append_child(root, p0))
  assert_true(scene.append_child(root, p1))
  assert_true(scene.append_child(p0, a))
  assert_true(scene.append_child(a, b))
  assert_true(scene.append_child(b, c))
  ignore(scene.flush_frame_by_plane())

  assert_true(scene.reparent(a, p1))
  let reparent_dmg = scene.flush_frame_by_plane()
  // a and b migrated 0 -> 1; c kept plane 2 and receives stacking-order damage ONLY on plane 2.
  assert_true(
    plane_damage_covers(
      reparent_dmg.get(0).unwrap_or([]),
      @math.Rect::new(0.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      reparent_dmg.get(0).unwrap_or([]),
      @math.Rect::new(30.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      reparent_dmg.get(1).unwrap_or([]),
      @math.Rect::new(0.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      reparent_dmg.get(1).unwrap_or([]),
      @math.Rect::new(30.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      reparent_dmg.get(2).unwrap_or([]),
      @math.Rect::new(90.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_false(
    plane_damage_covers(
      reparent_dmg.get(0).unwrap_or([]),
      @math.Rect::new(90.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_false(
    plane_damage_covers(
      reparent_dmg.get(1).unwrap_or([]),
      @math.Rect::new(90.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_false(scene.subtree_may_contain_plane(p0, 2))
  assert_true(scene.subtree_may_contain_plane(p1, 2))
  assert_false(scene.subtree_may_contain_plane(p1, 0))

  // Pure ancestor plane change (no reparent / no DIRTY_ORDER): p1 switches 1 -> 4;
  // a and b migrate 1 -> 4 while overridden descendant c (plane 2) emits ZERO damage on plane 2!
  assert_true(scene.set_plane(p1, Some(4)))
  let inherit_dmg = scene.flush_frame_by_plane()
  assert_true(
    plane_damage_covers(
      inherit_dmg.get(1).unwrap_or([]),
      @math.Rect::new(0.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      inherit_dmg.get(1).unwrap_or([]),
      @math.Rect::new(30.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      inherit_dmg.get(4).unwrap_or([]),
      @math.Rect::new(0.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      inherit_dmg.get(4).unwrap_or([]),
      @math.Rect::new(30.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_eq(inherit_dmg.get(2), None)
  assert_eq(inherit_dmg.get(0), None)

  // Detach and reattach to different plane in same frame.
  assert_true(scene.remove_child(p1, a))
  assert_true(scene.append_child(p0, a))
  let reattach_dmg = scene.flush_frame_by_plane()
  assert_true(
    plane_damage_covers(
      reattach_dmg.get(4).unwrap_or([]),
      @math.Rect::new(0.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      reattach_dmg.get(0).unwrap_or([]),
      @math.Rect::new(0.0, 0.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      reattach_dmg.get(2).unwrap_or([]),
      @math.Rect::new(90.0, 0.0, 20.0, 20.0),
    ),
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-03 & R-01: cross-plane container DIRTY_COMPOSITE, DIRTY_ORDER, and DIRTY_CLIP attribution" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Inkless plane-0 container wrapping a plane-1 child.
  let c_inkless = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0)),
    ),
    rect=@math.Rect::new(10.0, 10.0, 100.0, 100.0),
  )
  let child_p1 = scene.create_node(
    visual=plane_solid_box(220, 120, 30),
    rect=@math.Rect::new(0.0, 0.0, 80.0, 80.0),
    plane=Some(1),
  )
  assert_true(scene.append_child(root, c_inkless))
  assert_true(scene.append_child(c_inkless, child_p1))
  ignore(scene.flush_frame_by_plane())
  let expected_child = @math.Rect::new(10.0, 10.0, 80.0, 80.0)

  // 1. DIRTY_COMPOSITE (opacity change on inkless plane-0 container): damages plane 1 ONLY!
  assert_true(
    scene.set_visual(
      c_inkless,
      @primitive.NodeVisual::container(
        clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0)),
        opacity=0.5,
      ),
    ),
  )
  let comp_dmg = scene.flush_frame_by_plane()
  assert_eq(comp_dmg.get(0), None)
  assert_true(
    plane_damage_covers(comp_dmg.get(1).unwrap_or([]), expected_child),
  )

  // 2. DIRTY_ORDER (z_index change on inkless plane-0 container): damages plane 1 ONLY!
  assert_true(scene.set_z_index(c_inkless, 10))
  let order_dmg = scene.flush_frame_by_plane()
  assert_eq(order_dmg.get(0), None)
  assert_true(
    plane_damage_covers(order_dmg.get(1).unwrap_or([]), expected_child),
  )

  // 3. DIRTY_CLIP (clip change on inkless plane-0 container): damages plane 1 ONLY!
  assert_true(
    scene.set_visual(
      c_inkless,
      @primitive.NodeVisual::container(
        clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 40.0, 40.0)),
        opacity=0.5,
      ),
    ),
  )
  let clip_dmg = scene.flush_frame_by_plane()
  assert_eq(clip_dmg.get(0), None)
  assert_true(
    plane_damage_covers(clip_dmg.get(1).unwrap_or([]), expected_child),
  )

  // 4. Painted plane-0 container wrapping plane-1 child AND overflow plane-100 child:
  // opacity change damages plane 0, plane 1, and plane 100 accurately.
  let c_painted = scene.create_node(
    visual=plane_solid_box(30, 30, 30),
    rect=@math.Rect::new(200.0, 200.0, 100.0, 100.0),
  )
  let k1 = scene.create_node(
    visual=plane_solid_box(200, 30, 30),
    rect=@math.Rect::new(10.0, 10.0, 20.0, 20.0),
    plane=Some(1),
  )
  let k100 = scene.create_node(
    visual=plane_solid_box(30, 30, 200),
    rect=@math.Rect::new(50.0, 50.0, 25.0, 25.0),
    plane=Some(100),
  )
  assert_true(scene.append_child(root, c_painted))
  assert_true(scene.append_child(c_painted, k1))
  assert_true(scene.append_child(c_painted, k100))
  ignore(scene.flush_frame_by_plane())

  assert_true(
    scene.set_visual(
      c_painted,
      @primitive.NodeVisual::from_box(
        @primitive.BoxVisual::solid(@math.Color::from_rgb8(30, 30, 30)),
        opacity=0.4,
      ),
    ),
  )
  let multi_dmg = scene.flush_frame_by_plane()
  assert_true(
    plane_damage_covers(
      multi_dmg.get(0).unwrap_or([]),
      @math.Rect::new(200.0, 200.0, 100.0, 100.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      multi_dmg.get(1).unwrap_or([]),
      @math.Rect::new(210.0, 210.0, 20.0, 20.0),
    ),
  )
  assert_true(
    plane_damage_covers(
      multi_dmg.get(100).unwrap_or([]),
      @math.Rect::new(250.0, 250.0, 25.0, 25.0),
    ),
  )

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-03: mark_plane_full_viewport_dirty, empty tracker reclamation, mark_full_viewport_dirty, and flush_frame compat" {
  let rt = @delta.Runtime::new()
  let cfg = @spatial.DamageConfig::default().with_max_rects(2)
  let scene = @scene.SceneGraph::new(rt, damage_config=cfg)
  let root = scene.root()
  let vp = @math.Rect::new(0.0, 0.0, 1024.0, 768.0)

  // Empty plane with zero live nodes still returns full viewport when marked, then reclaims tracker.
  scene.mark_plane_full_viewport_dirty(9)
  assert_true(scene.is_dirty())
  let empty_plane_dmg = scene.flush_frame_by_plane(viewport=vp)
  assert_eq(empty_plane_dmg.length(), 1)
  assert_eq(empty_plane_dmg.get(9), Some([vp]))
  assert_eq(empty_plane_dmg.get(0), None)
  assert_false(scene.is_dirty())
  assert_true(scene.flush_frame_by_plane(viewport=vp).is_empty())

  // Transient plane IDs marked and flushed must not accumulate in plane_damages.
  for p = 1000; p < 1050; p = p + 1 {
    scene.mark_plane_full_viewport_dirty(p)
    let d = scene.flush_frame_by_plane(viewport=vp)
    assert_eq(d.get(p), Some([vp]))
  }
  assert_false(scene.is_dirty())

  // Live nodes on planes 0, 1, -3, 70 + just-emptied plane 5 with pending tombstone.
  let n0 = scene.create_node(
    visual=plane_solid_box(200, 0, 0),
    rect=@math.Rect::new(0.0, 0.0, 20.0, 20.0),
  )
  let n1 = scene.create_node(
    visual=plane_solid_box(0, 200, 0),
    rect=@math.Rect::new(200.0, 0.0, 20.0, 20.0),
    plane=Some(1),
  )
  let n_neg = scene.create_node(
    visual=plane_solid_box(0, 0, 200),
    rect=@math.Rect::new(400.0, 0.0, 20.0, 20.0),
    plane=Some(-3),
  )
  let n_high = scene.create_node(
    visual=plane_solid_box(200, 200, 0),
    rect=@math.Rect::new(600.0, 0.0, 20.0, 20.0),
    plane=Some(70),
  )
  let n5 = scene.create_node(
    visual=plane_solid_box(200, 0, 200),
    rect=@math.Rect::new(800.0, 0.0, 20.0, 20.0),
    plane=Some(5),
  )
  assert_true(scene.append_child(root, n0))
  assert_true(scene.append_child(root, n1))
  assert_true(scene.append_child(root, n_neg))
  assert_true(scene.append_child(root, n_high))
  assert_true(scene.append_child(root, n5))
  ignore(scene.flush_frame_by_plane())

  // Remove n5 (leaves tombstone on plane 5) and mark_full_viewport_dirty().
  assert_true(scene.remove_node(n5))
  scene.mark_full_viewport_dirty()
  assert_true(scene.is_dirty())
  let full_all = scene.flush_frame_by_plane(viewport=vp)
  // Keys must be deterministic ascending: -3, 0, 1, 5, 70 (and NO reclaimed 9 or 1000..1049!).
  let keys = full_all.keys().to_array()
  assert_eq(keys, [-3, 0, 1, 5, 70])
  for k in keys {
    assert_eq(full_all.get(k), Some([vp]))
  }
  assert_false(scene.is_dirty())

  // Backward-compatible flush_frame merges multi-plane rects while respecting DamageConfig::max_rects (2).
  assert_true(scene.set_rect(n0, @math.Rect::new(10.0, 10.0, 20.0, 20.0)))
  assert_true(scene.set_rect(n1, @math.Rect::new(210.0, 10.0, 20.0, 20.0)))
  assert_true(scene.set_rect(n_neg, @math.Rect::new(410.0, 10.0, 20.0, 20.0)))
  assert_true(scene.set_rect(n_high, @math.Rect::new(610.0, 10.0, 20.0, 20.0)))
  let merged = scene.flush_frame(viewport=vp)
  assert_true(merged.length() > 0 && merged.length() <= 2)
  assert_true(
    plane_damage_covers(merged, @math.Rect::new(10.0, 10.0, 20.0, 20.0)),
  )
  assert_true(
    plane_damage_covers(merged, @math.Rect::new(610.0, 10.0, 20.0, 20.0)),
  )

  // Static frame returns [] for flush_frame as well.
  assert_eq(scene.flush_frame(viewport=vp), [])

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-03 & L-03: dispose resets root bind_plane, plane_damages, full_viewport_all_planes, subtree_plane_mask, and rejects cleanup set_plane" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let vp = @math.Rect::new(0.0, 0.0, 800.0, 600.0)

  let root_plane : @delta.Atom[Int32?] = @delta.atom(rt, None)
  let mut cleanup_write_ok = true
  assert_true(
    scene.bind_plane(root, () => {
      rt.on_cleanup(() => cleanup_write_ok = scene.set_plane(root, Some(8)))
      root_plane.get()
    }),
  )

  let child = scene.create_node(
    visual=plane_solid_box(200, 100, 50),
    rect=@math.Rect::new(0.0, 0.0, 40.0, 40.0),
    plane=Some(1),
  )
  let child_plane : @delta.Atom[Int32?] = @delta.atom(rt, Some(1))
  assert_true(scene.bind_plane(child, () => child_plane.get()))
  assert_true(scene.append_child(root, child))
  ignore(scene.flush_frame_by_plane())
  assert_true(scene.subtree_may_contain_plane(root, 1))

  scene.mark_plane_full_viewport_dirty(42)
  scene.mark_full_viewport_dirty()
  assert_true(scene.is_dirty())

  scene.dispose()
  root_plane.dispose()
  child_plane.dispose()
  assert_false(cleanup_write_ok)
  assert_false(scene.is_dirty())
  assert_true(scene.flush_frame_by_plane(viewport=vp).is_empty())
  assert_false(scene.subtree_may_contain_plane(root, 1))
  assert_true(scene.subtree_may_contain_plane(root, 0))
  assert_eq(scene.effective_plane(root), Some(0))
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())

  // Graph remains cleanly reusable after dispose().
  let reused = scene.create_node(
    visual=plane_solid_box(50, 150, 200),
    rect=@math.Rect::new(5.0, 5.0, 30.0, 30.0),
    plane=Some(2),
  )
  assert_true(scene.append_child(root, reused))
  let reused_dmg = scene.flush_frame_by_plane()
  assert_eq(reused_dmg.get(0), None)
  assert_true(
    plane_damage_covers(
      reused_dmg.get(2).unwrap_or([]),
      @math.Rect::new(5.0, 5.0, 30.0, 30.0),
    ),
  )
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "REQ-02 & REQ-03: bind_children_list Clear/Splice, detached re-mount after clear_detached_subtree, and simultaneous container composite + child plane switch" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()
  let vp = @math.Rect::new(0.0, 0.0, 640.0, 480.0)

  // 1. RxList bind_children_list Splice & Clear properly shrink subtree_plane_mask and route tombstones.
  let list_host = scene.create_node()
  assert_true(scene.append_child(root, list_host))
  let item_box = @math.Rect::new(15.0, 25.0, 35.0, 25.0)
  let ov_item = scene.create_node(
    visual=plane_solid_box(220, 80, 160),
    rect=item_box,
    plane=Some(3),
  )
  let rx_kids = @delta.rx_list(rt, [ov_item])
  assert_true(scene.bind_children_list(list_host, rx_kids))
  assert_true(scene.subtree_may_contain_plane(root, 3))
  let mount_dmg = scene.flush_frame_by_plane()
  assert_eq(mount_dmg.get(0), None)
  assert_true(plane_damage_covers(mount_dmg.get(3).unwrap_or([]), item_box))

  // Clear RxList -> detaches ov_item -> tombstone on plane 3 & root mask shrinks bit 3.
  rx_kids.clear()
  let clear_dmg = scene.flush_frame_by_plane()
  assert_eq(clear_dmg.get(0), None)
  assert_true(plane_damage_covers(clear_dmg.get(3).unwrap_or([]), item_box))
  assert_false(scene.subtree_may_contain_plane(list_host, 3))
  assert_false(scene.subtree_may_contain_plane(root, 3))

  // Just-emptied plane 3 still honors mark_plane_full_viewport_dirty(3) and reclaims tracker.
  scene.mark_plane_full_viewport_dirty(3)
  let emptied_vp = scene.flush_frame_by_plane(viewport=vp)
  assert_eq(emptied_vp.get(3), Some([vp]))
  assert_eq(emptied_vp.get(0), None)
  assert_false(scene.is_dirty())

  assert_true(scene.unbind_children_list(list_host))
  rx_kids.dispose()

  // 2. Detached subtree cleared via clear_detached_subtree keeps descendant override mask when re-mounted before flush.
  let wrapper = scene.create_node()
  let deep_ov = scene.create_node(
    visual=plane_solid_box(10, 180, 220),
    rect=@math.Rect::new(40.0, 40.0, 30.0, 30.0),
    plane=Some(8),
  )
  assert_true(scene.append_child(wrapper, deep_ov))
  assert_true(scene.append_child(root, wrapper))
  ignore(scene.flush_frame_by_plane())
  assert_true(scene.remove_child(root, wrapper))
  let detach_clear = scene.flush_frame_by_plane()
  assert_true(
    plane_damage_covers(
      detach_clear.get(8).unwrap_or([]),
      @math.Rect::new(40.0, 40.0, 30.0, 30.0),
    ),
  )
  assert_false(scene.subtree_may_contain_plane(root, 8))

  // Re-attach wrapper BEFORE flush: root must immediately know plane 8 may be present!
  assert_true(scene.append_child(root, wrapper))
  assert_true(scene.subtree_may_contain_plane(root, 8))
  ignore(scene.flush_frame_by_plane())
  assert_true(scene.subtree_may_contain_plane(root, 8))

  // 3. Simultaneous DIRTY_COMPOSITE on inkless plane-0 container + child set_plane(1 -> 2).
  let comp_box = @math.Rect::new(100.0, 100.0, 50.0, 50.0)
  let comp_container = scene.create_node()
  let comp_child = scene.create_node(
    visual=plane_solid_box(90, 220, 90),
    rect=comp_box,
    plane=Some(1),
  )
  assert_true(scene.append_child(root, comp_container))
  assert_true(scene.append_child(comp_container, comp_child))
  ignore(scene.flush_frame_by_plane())

  assert_true(
    scene.set_visual(
      comp_container,
      @primitive.NodeVisual::container(opacity=0.6),
    ),
  )
  assert_true(scene.set_plane(comp_child, Some(2)))
  let combo_dmg = scene.flush_frame_by_plane()
  assert_eq(combo_dmg.get(0), None)
  assert_true(plane_damage_covers(combo_dmg.get(1).unwrap_or([]), comp_box))
  assert_true(plane_damage_covers(combo_dmg.get(2).unwrap_or([]), comp_box))

  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
