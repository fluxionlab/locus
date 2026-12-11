///|
test "next_gen wraps MAX_GEN to 1 and never emits 0" {
  assert_eq(next_gen(0), 1)
  assert_eq(next_gen(-42), 1)
  assert_eq(next_gen(1), 2)
  assert_eq(next_gen(MAX_GEN), 1)
}

///|
test "GenArena slot generation wrap-around from MAX_GEN never produces gen == 0" {
  let arena : GenArena[Int32] = GenArena::new()
  let id1 = arena.alloc(1)
  arena.slots[0].gen = MAX_GEN
  let max_id : SceneNodeId = { index: 0, gen: MAX_GEN }
  assert_false(arena.contains(id1))
  assert_true(arena.contains(max_id))
  assert_eq(arena.remove(max_id), Some(1))
  assert_eq(arena.slots[0].gen, 1)
  let wrapped = arena.alloc(2)
  assert_eq(wrapped.index(), 0)
  assert_eq(wrapped.gen(), 1)
  assert_true(wrapped.is_valid())
  assert_false(arena.contains(max_id))
  // Also verify clear() wraps MAX_GEN to 1
  arena.slots[0].gen = MAX_GEN
  arena.clear()
  assert_eq(arena.slots[0].gen, 1)
  let after_clear = arena.alloc(3)
  assert_eq(after_clear.gen(), 1)
  assert_true(after_clear.is_valid())
}
