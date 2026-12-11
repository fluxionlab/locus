///|
test "SceneNodeId sentinel, packing, and invalid u64 normalization" {
  let none = @math.SceneNodeId::none()
  assert_true(none.is_none())
  assert_false(none.is_valid())
  assert_eq(none.index(), 0)
  assert_eq(none.gen(), 0)
  assert_eq(none.to_u64(), 0UL)
  assert_eq(@math.SceneNodeId::from_u64(0UL), none)

  // gen == 0 with non-zero index normalizes to none
  assert_eq(@math.SceneNodeId::from_u64(42UL), none)
  assert_eq(@math.SceneNodeId::from_u64(0xFFFF_FFFFUL), none)

  // negative gen (bit 63 set) normalizes to none
  assert_eq(@math.SceneNodeId::from_u64(0x8000_0000_0000_0000UL), none)
  assert_eq(@math.SceneNodeId::from_u64(0xFFFF_FFFF_0000_0005UL), none)

  // negative index (bit 31 set) normalizes to none
  assert_eq(@math.SceneNodeId::from_u64((1UL << 32) | 0x8000_0000UL), none)
  assert_eq(@math.SceneNodeId::from_u64((7UL << 32) | 0xFFFF_FFFFUL), none)

  // max valid (index = INT32_MAX, gen = INT32_MAX) roundtrips losslessly
  let max_packed = (2147483647UL << 32) | 2147483647UL
  let max_id = @math.SceneNodeId::from_u64(max_packed)
  assert_true(max_id.is_valid())
  assert_false(max_id.is_none())
  assert_eq(max_id.index(), 2147483647)
  assert_eq(max_id.gen(), 2147483647)
  assert_eq(max_id.to_u64(), max_packed)
}

///|
test "GenArena basic CRUD, HashMap key usage, and out-of-bounds rejection" {
  let arena : @math.GenArena[String] = @math.GenArena::new()
  assert_true(arena.is_empty())
  assert_eq(arena.active_count(), 0)
  assert_eq(arena.capacity(), 0)
  assert_eq(arena.ids().length(), 0)

  let a = arena.alloc("alpha")
  let b = arena.alloc("beta")
  assert_true(a.is_valid())
  assert_true(b.is_valid())
  assert_eq(a.index(), 0)
  assert_eq(a.gen(), 1)
  assert_eq(b.index(), 1)
  assert_eq(b.gen(), 1)
  assert_eq(arena.active_count(), 2)
  assert_false(arena.is_empty())
  assert_eq(arena.capacity(), 2)
  assert_true(arena.contains(a))
  assert_eq(arena.get(a), Some("alpha"))
  assert_eq(arena.get(b), Some("beta"))

  // to_u64 / from_u64 lossless roundtrip on live handles
  let unpacked_b = @math.SceneNodeId::from_u64(b.to_u64())
  assert_eq(unpacked_b, b)
  assert_eq(arena.get(unpacked_b), Some("beta"))

  // Eq & Hash as Map key
  let tags : Map[@math.SceneNodeId, Int32] = Map([])
  tags[a] = 100
  tags[b] = 200
  assert_eq(tags.get(a), Some(100))
  assert_eq(tags.get(unpacked_b), Some(200))

  // set and update
  assert_true(arena.set(a, "alpha-2"))
  assert_eq(arena.get(a), Some("alpha-2"))
  assert_true(arena.update(b, fn(s) { s + "!" }))
  assert_eq(arena.get(b), Some("beta!"))

  // sentinel, out-of-bounds, and wrong-gen handles are rejected safely
  let none = @math.SceneNodeId::none()
  assert_false(arena.contains(none))
  assert_eq(arena.get(none), None)
  assert_false(arena.set(none, "x"))
  assert_false(arena.update(none, fn(s) { s }))
  assert_eq(arena.remove(none), None)

  let oob = @math.SceneNodeId::from_u64((1UL << 32) | 999UL)
  assert_false(arena.contains(oob))
  assert_eq(arena.get(oob), None)
  assert_false(arena.set(oob, "x"))
  assert_false(arena.update(oob, fn(s) { s }))
  assert_eq(arena.remove(oob), None)

  let wrong_gen = @math.SceneNodeId::from_u64((99UL << 32) | 0UL)
  assert_false(arena.contains(wrong_gen))
  assert_eq(arena.get(wrong_gen), None)
  assert_false(arena.set(wrong_gen, "x"))
  assert_eq(arena.remove(wrong_gen), None)
}

///|
test "GenArena high-frequency slot reuse ABA defense and gen never zero" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let stale : Array[@math.SceneNodeId] = []
  let mut last_id = @math.SceneNodeId::none()
  for i = 0; i < 1000; i = i + 1 {
    let id = arena.alloc(i)
    assert_eq(id.index(), 0)
    assert_true(id.gen() > 0)
    assert_eq(id.gen(), i + 1)
    assert_eq(arena.get(id), Some(i))
    // Every previous generation must be rejected against the live slot
    if last_id.is_valid() {
      assert_false(arena.contains(last_id))
      assert_eq(arena.get(last_id), None)
      assert_false(arena.set(last_id, -1))
      assert_false(arena.update(last_id, fn(v) { v + 1 }))
      assert_eq(arena.remove(last_id), None)
    }
    assert_eq(arena.remove(id), Some(i))
    assert_eq(arena.remove(id), None)
    if i % 50 == 0 {
      stale.push(id)
    }
    last_id = id
  }
  assert_eq(arena.active_count(), 0)
  assert_eq(arena.capacity(), 1)
  let fresh = arena.alloc(777)
  assert_eq(fresh.index(), 0)
  assert_eq(fresh.gen(), 1001)
  for i = 0; i < stale.length(); i = i + 1 {
    let old = stale[i]
    assert_false(arena.contains(old))
    assert_eq(arena.get(old), None)
    assert_false(arena.set(old, 0))
    assert_eq(arena.remove(old), None)
  }
  assert_eq(arena.get(fresh), Some(777))
}

///|
test "GenArena clear advances generations and avoids free-list duplication" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let id0 = arena.alloc(10)
  let id1 = arena.alloc(20)
  let id2 = arena.alloc(30)
  // Remove middle slot before clear so both occupied and vacant slots exist
  assert_eq(arena.remove(id1), Some(20))
  assert_eq(arena.active_count(), 2)

  // Double clear is idempotent and does not duplicate free-list slots
  arena.clear()
  arena.clear()
  assert_true(arena.is_empty())
  assert_eq(arena.active_count(), 0)
  assert_eq(arena.capacity(), 3)
  assert_false(arena.contains(id0))
  assert_false(arena.contains(id1))
  assert_false(arena.contains(id2))
  assert_eq(arena.get(id0), None)
  assert_eq(arena.get(id2), None)

  // Re-allocating 3 entries must reuse the 3 existing slots with distinct indices
  // and strictly higher generations than pre-clear handles
  let n0 = arena.alloc(100)
  let n1 = arena.alloc(200)
  let n2 = arena.alloc(300)
  assert_eq(arena.capacity(), 3)
  assert_eq(arena.active_count(), 3)
  assert_true(n0.index() != n1.index())
  assert_true(n1.index() != n2.index())
  assert_true(n0.index() != n2.index())
  assert_true(n0.gen() >= 2)
  assert_true(n1.gen() >= 2)
  assert_true(n2.gen() >= 2)
  assert_false(arena.contains(id0))
  assert_false(arena.contains(id1))
  assert_false(arena.contains(id2))
}

///|
test "GenArena alloc_with re-entrancy, update re-entrancy, and controlled iteration" {
  let arena : @math.GenArena[String] = @math.GenArena::new()
  let mut inner_a = @math.SceneNodeId::none()
  let mut inner_b = @math.SceneNodeId::none()
  let mut observed_valid = false
  let mut observed_contains = true
  let mut observed_get : String? = Some("unexpected")
  let mut observed_remove : String? = Some("unexpected")
  let mut child_b_distinct_outer = false
  let mut child_b_distinct_a = false
  let outer = arena.alloc_with(fn(self_id) {
    observed_valid = self_id.is_valid()
    // Reserved slot is not yet live and cannot be read or prematurely removed
    observed_contains = arena.contains(self_id)
    observed_get = arena.get(self_id)
    observed_remove = arena.remove(self_id)
    // Re-entrant allocations must not collide with reserved slot
    inner_a = arena.alloc("child-a")
    inner_b = arena.alloc_with(fn(child_id) {
      child_b_distinct_outer = child_id.index() != self_id.index()
      child_b_distinct_a = child_id.index() != inner_a.index()
      "child-b"
    })
    "parent"
  })
  assert_true(observed_valid)
  assert_false(observed_contains)
  assert_eq(observed_get, None)
  assert_eq(observed_remove, None)
  assert_true(child_b_distinct_outer)
  assert_true(child_b_distinct_a)
  assert_eq(arena.active_count(), 3)
  assert_true(outer.index() != inner_a.index())
  assert_true(outer.index() != inner_b.index())
  assert_eq(arena.get(outer), Some("parent"))
  assert_eq(arena.get(inner_a), Some("child-a"))
  assert_eq(arena.get(inner_b), Some("child-b"))

  // Re-entrant remove inside update must return false and keep slot removed
  let removed_during_update = arena.update(inner_a, fn(cur) {
    ignore(arena.remove(inner_a))
    cur + "-mutated"
  })
  assert_false(removed_during_update)
  assert_false(arena.contains(inner_a))
  assert_eq(arena.get(inner_a), None)
  assert_eq(arena.active_count(), 2)

  // Controlled iteration skips vacant slots in ascending index order
  let seen_ids : Array[@math.SceneNodeId] = []
  let seen_vals : Array[String] = []
  arena.each(fn(id, v) {
    seen_ids.push(id)
    seen_vals.push(v)
  })
  assert_eq(seen_ids, [outer, inner_b])
  assert_eq(seen_vals, ["parent", "child-b"])
  assert_eq(arena.ids(), [outer, inner_b])
}
