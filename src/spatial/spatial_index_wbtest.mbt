///|
test "SpatialIndex free_list reuses slots with zero slot leaks across churn" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let index = SpatialIndex::new()
  let ids : Array[@math.SceneNodeId] = Array(capacity=500)

  for i = 0; i < 500; i = i + 1 {
    let id = arena.alloc(i)
    ids.push(id)
    assert_true(
      index.upsert(
        id,
        @math.Rect::new((i * 10).to_double(), (i % 25 * 10).to_double(), 8.0, 8.0),
      ),
    )
  }
  assert_eq(index.nodes.length(), 999)
  assert_eq(index.free_list.length(), 0)
  assert_true(index.validate_invariants())

  // Remove all 500 entries: every allocated slot returns to free_list
  for i = 0; i < 500; i = i + 1 {
    assert_true(index.remove(ids[i]))
  }
  assert_eq(index.active_count(), 0)
  assert_eq(index.nodes.length(), 999)
  assert_eq(index.free_list.length(), 999)
  assert_true(index.validate_invariants())

  // Re-insert 500 entries: 100% slot reuse, zero growth in backing array
  for i = 0; i < 500; i = i + 1 {
    assert_true(
      index.upsert(
        ids[i],
        @math.Rect::new((i * 12).to_double(), (i % 10 * 20).to_double(), 9.0, 9.0),
      ),
    )
  }
  assert_eq(index.nodes.length(), 999)
  assert_eq(index.free_list.length(), 0)
  assert_true(index.validate_invariants())

  // Repeated in-place movements keep slot capacity strictly bounded
  for i = 0; i < 500; i = i + 1 {
    assert_true(
      index.upsert(
        ids[i],
        @math.Rect::new(
          (i * 12 + 3).to_double(),
          (i % 10 * 20 + 5).to_double(),
          9.0,
          9.0,
        ),
      ),
    )
  }
  assert_true(index.nodes.length() <= 1000)
  assert_true(index.validate_invariants())
}

///|
test "SpatialIndex validate_invariants rejects corrupted internal states" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()

  // Helper to build a valid 3-leaf tree
  let make_tree = fn() -> (SpatialIndex, Array[@math.SceneNodeId]) raise {
    let idx = SpatialIndex::new()
    let ids = [arena.alloc(1), arena.alloc(2), arena.alloc(3)]
    let _ = idx.upsert(ids[0], @math.Rect::new(0.0, 0.0, 10.0, 10.0))
    let _ = idx.upsert(ids[1], @math.Rect::new(20.0, 0.0, 10.0, 10.0))
    let _ = idx.upsert(ids[2], @math.Rect::new(40.0, 0.0, 10.0, 10.0))
    assert_true(idx.validate_invariants())
    (idx, ids)
  }

  // 1. Corrupted parent back-pointer
  let (t1, _) = make_tree()
  let left1 = t1.nodes[t1.root].left
  t1.nodes[left1].parent = NULL_NODE
  assert_false(t1.validate_invariants())

  // 2. Cycle in child links
  let (t2, _) = make_tree()
  t2.nodes[t2.root].left = t2.root
  assert_false(t2.validate_invariants())

  // 3. Empty AABB stored in tree
  let (t3, _) = make_tree()
  t3.nodes[t3.root].aabb = @math.Rect::empty()
  assert_false(t3.validate_invariants())

  // 4. Stale internal AABB not matching union(left, right)
  let (t4, _) = make_tree()
  t4.nodes[t4.root].aabb = @math.Rect::new(0.0, 0.0, 1.0, 1.0)
  assert_false(t4.validate_invariants())

  // 5. Wrong internal height
  let (t5, _) = make_tree()
  t5.nodes[t5.root].height = 99
  assert_false(t5.validate_invariants())

  // 6. Active count / map desync
  let (t6, _) = make_tree()
  t6.active = 2
  assert_false(t6.validate_invariants())

  // 7. Free-list slot leak (unreachable slot not in free_list)
  let (t7, ids7) = make_tree()
  assert_true(t7.remove(ids7[0]))
  assert_true(t7.validate_invariants())
  let _ = t7.free_list.pop()
  assert_false(t7.validate_invariants())

  // 8. Duplicate slot in free_list
  let (t8, ids8) = make_tree()
  assert_true(t8.remove(ids8[0]))
  let dup = t8.free_list[0]
  t8.free_list.push(dup)
  assert_false(t8.validate_invariants())

  // 9. Corrupted node metadata in free_list
  let (t9, ids9) = make_tree()
  assert_true(t9.remove(ids9[0]))
  t9.nodes[t9.free_list[0]].height = 0
  assert_false(t9.validate_invariants())
}
