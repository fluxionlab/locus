///|
fn sort_ids(ids : Array[@math.SceneNodeId]) -> Array[UInt64] {
  let out : Array[UInt64] = Array(capacity=ids.length())
  for i = 0; i < ids.length(); i = i + 1 {
    out.push(ids[i].to_u64())
  }
  out.sort()
  out
}

///|
fn brute_query_point(
  truth : Map[@math.SceneNodeId, @math.Rect],
  pt : @math.Vec2,
) -> Array[@math.SceneNodeId] {
  let out : Array[@math.SceneNodeId] = []
  truth.each(fn(id, rect) {
    if rect.contains_point(pt) {
      out.push(id)
    }
  })
  out
}

///|
fn brute_query_rect(
  truth : Map[@math.SceneNodeId, @math.Rect],
  region : @math.Rect,
) -> Array[@math.SceneNodeId] {
  let out : Array[@math.SceneNodeId] = []
  if region.is_empty() {
    return out
  }
  truth.each(fn(id, rect) {
    if rect.intersects(region) {
      out.push(id)
    }
  })
  out
}

///|
fn brute_union(truth : Map[@math.SceneNodeId, @math.Rect]) -> @math.Rect {
  let mut acc = @math.Rect::empty()
  truth.each(fn(_id, rect) { acc = acc.union(rect) })
  acc
}

///|
fn lcg_next(state : Ref[UInt]) -> UInt {
  state.val = state.val * 1664525U + 1013904223U
  state.val
}

///|
fn rand_range_i32(state : Ref[UInt], bound : Int32) -> Int32 {
  let v = (lcg_next(state) >> 8).reinterpret_as_int()
  let m = v % bound
  if m < 0 {
    m + bound
  } else {
    m
  }
}

///|
test "SpatialIndex empty state, single-node lifecycle, and clear" {
  let index = @spatial.SpatialIndex::new()
  assert_true(index.is_empty())
  assert_eq(index.active_count(), 0)
  assert_true(index.root_bounds().is_empty())
  assert_eq(index.tree_height(), 0)
  assert_eq(index.last_query_visited_nodes(), 0)
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_true(index.validate_invariants())

  assert_eq(index.query_point(@math.Vec2::new(5.0, 5.0)), [])
  assert_eq(index.last_query_visited_nodes(), 0)
  assert_eq(index.query_rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0)), [])
  assert_eq(index.last_query_visited_nodes(), 0)

  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let id1 = arena.alloc(1)
  assert_false(index.contains(id1))
  assert_eq(index.get_aabb(id1), None)
  assert_false(index.remove(id1))
  assert_eq(index.last_update_visited_nodes(), 0)

  // Insert single node
  let r1 = @math.Rect::new(10.0, 20.0, 30.0, 40.0)
  assert_true(index.upsert(id1, r1))
  assert_false(index.is_empty())
  assert_eq(index.active_count(), 1)
  assert_eq(index.tree_height(), 1)
  assert_eq(index.root_bounds(), r1)
  assert_true(index.contains(id1))
  assert_eq(index.get_aabb(id1), Some(r1))
  assert_eq(index.last_update_visited_nodes(), 1)
  assert_true(index.validate_invariants())

  // Update single root node in place
  let r2 = @math.Rect::new(-50.0, -30.0, 20.0, 15.0)
  assert_true(index.upsert(id1, r2))
  assert_eq(index.active_count(), 1)
  assert_eq(index.tree_height(), 1)
  assert_eq(index.root_bounds(), r2)
  assert_eq(index.get_aabb(id1), Some(r2))
  assert_eq(index.last_update_visited_nodes(), 1)
  assert_true(index.validate_invariants())

  // Remove single node -> back to empty
  assert_true(index.remove(id1))
  assert_true(index.is_empty())
  assert_eq(index.active_count(), 0)
  assert_eq(index.tree_height(), 0)
  assert_true(index.root_bounds().is_empty())
  assert_false(index.contains(id1))
  assert_eq(index.get_aabb(id1), None)
  assert_true(index.validate_invariants())

  // Re-insert multiple nodes then clear()
  let id2 = arena.alloc(2)
  let id3 = arena.alloc(3)
  assert_true(index.upsert(id1, r1))
  assert_true(index.upsert(id2, r2))
  assert_true(index.upsert(id3, @math.Rect::new(100.0, 200.0, 50.0, 50.0)))
  assert_eq(index.active_count(), 3)
  assert_true(index.validate_invariants())

  index.clear()
  assert_true(index.is_empty())
  assert_eq(index.active_count(), 0)
  assert_eq(index.tree_height(), 0)
  assert_true(index.root_bounds().is_empty())
  assert_eq(index.last_query_visited_nodes(), 0)
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.contains(id1))
  assert_true(index.validate_invariants())

  // Usable again after clear
  assert_true(index.upsert(id2, r1))
  assert_eq(index.active_count(), 1)
  assert_eq(index.root_bounds(), r1)
  assert_true(index.validate_invariants())
}

///|
test "SpatialIndex filters invalid handles, empty/non-finite rects, and O(1) short-circuits unchanged AABBs" {
  let index = @spatial.SpatialIndex::new()
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let invalid = @math.SceneNodeId::none()
  let invalid_from_u64 = @math.SceneNodeId::from_u64(0UL)
  let box_a = @math.Rect::new(-200.0, -150.0, 40.0, 30.0)
  let box_b = @math.Rect::new(-100.0, -80.0, 20.0, 20.0)

  // Invalid handles ignored safely with zero visited nodes
  let invalid_zero_gen = @math.SceneNodeId::from_u64(0x0000_0000_0000_0005UL)
  let invalid_neg_gen = @math.SceneNodeId::from_u64(0xFFFF_FFFF_0000_0001UL)
  let invalid_neg_idx = @math.SceneNodeId::from_u64(0x0000_0001_FFFF_FFFFUL)
  assert_false(index.upsert(invalid, box_a))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.upsert(invalid_from_u64, box_a))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.upsert(invalid_zero_gen, box_a))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.upsert(invalid_neg_gen, box_a))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.upsert(invalid_neg_idx, box_a))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.remove(invalid))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.contains(invalid))
  assert_eq(index.get_aabb(invalid), None)

  let id_a = arena.alloc(1)
  let id_b = arena.alloc(2)
  let id_c = arena.alloc(3)
  assert_true(index.upsert(id_a, box_a))
  assert_true(index.upsert(id_b, box_b))
  assert_eq(index.root_bounds(), box_a.union(box_b))

  // Empty, degenerate, and non-finite rects on absent handle are ignored and
  // never pollute negative-coordinate ancestor bounds toward (0, 0)
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  assert_false(index.upsert(id_c, @math.Rect::empty()))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.upsert(id_c, @math.Rect::new(10.0, 10.0, 0.0, 25.0)))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.upsert(id_c, @math.Rect::new(10.0, 10.0, 25.0, -1.0)))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.upsert(id_c, @math.Rect::new(nan, 0.0, 10.0, 10.0)))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_false(index.upsert(id_c, @math.Rect::new(pos_inf, 0.0, 10.0, 10.0)))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_eq(index.active_count(), 2)
  assert_false(index.contains(id_c))
  assert_eq(index.root_bounds(), box_a.union(box_b))
  assert_true(index.validate_invariants())

  // Unchanged AABB short-circuits in O(1) with zero tree node visits
  assert_false(index.upsert(id_a, box_a))
  assert_eq(index.last_update_visited_nodes(), 0)
  let id_zero = arena.alloc(4)
  let zero_rect = @math.Rect::new(0.0, 0.0, 10.0, 10.0)
  let neg_zero_rect = @math.Rect::new(-0.0, -0.0, 10.0, 10.0)
  assert_true(index.upsert(id_zero, zero_rect))
  assert_false(index.upsert(id_zero, neg_zero_rect))
  assert_eq(index.last_update_visited_nodes(), 0)
  assert_true(index.remove(id_zero))

  // Passing empty rect for an existing handle removes it and tightens root_bounds
  assert_true(index.upsert(id_b, @math.Rect::empty()))
  assert_eq(index.active_count(), 1)
  assert_false(index.contains(id_b))
  assert_eq(index.get_aabb(id_b), None)
  assert_eq(index.root_bounds(), box_a)
  assert_true(index.validate_invariants())

  // Passing empty rect again for the now-removed handle returns false
  assert_false(index.upsert(id_b, @math.Rect::empty()))
  assert_eq(index.last_update_visited_nodes(), 0)
}

///|
test "SpatialIndex preserves ABA safety across GenArena slot reuse" {
  let arena : @math.GenArena[String] = @math.GenArena::new()
  let index = @spatial.SpatialIndex::new()

  let id_old = arena.alloc("old")
  let rect_old = @math.Rect::new(0.0, 0.0, 20.0, 20.0)
  assert_true(index.upsert(id_old, rect_old))

  // Recycle the arena slot to obtain a new generation at the exact same index
  let _ = arena.remove(id_old)
  let id_new = arena.alloc("new")
  assert_eq(id_old.index(), id_new.index())
  assert_true(id_old.gen() != id_new.gen())

  // SpatialIndex distinguishes the two handles cleanly
  assert_true(index.contains(id_old))
  assert_false(index.contains(id_new))
  assert_eq(index.get_aabb(id_old), Some(rect_old))
  assert_eq(index.get_aabb(id_new), None)

  let rect_new = @math.Rect::new(100.0, 100.0, 30.0, 30.0)
  assert_true(index.upsert(id_new, rect_new))
  assert_eq(index.active_count(), 2)
  assert_eq(index.query_point(@math.Vec2::new(5.0, 5.0)), [id_old])
  assert_eq(index.query_point(@math.Vec2::new(110.0, 110.0)), [id_new])

  assert_true(index.remove(id_old))
  assert_false(index.contains(id_old))
  assert_true(index.contains(id_new))
  assert_eq(index.active_count(), 1)
  assert_eq(index.root_bounds(), rect_new)
  assert_true(index.validate_invariants())
}

///|
test "SpatialIndex query_point half-open semantics and query_rect strict intersection semantics" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let index = @spatial.SpatialIndex::new()

  let id_left = arena.alloc(1)
  let id_right = arena.alloc(2)
  let id_overlap = arena.alloc(3)
  let id_neg = arena.alloc(4)

  let r_left = @math.Rect::new(10.0, 20.0, 20.0, 30.0) // [10, 30) x [20, 50)
  let r_right = @math.Rect::new(30.0, 20.0, 20.0, 30.0) // [30, 50) x [20, 50)
  let r_overlap = @math.Rect::new(25.0, 40.0, 15.0, 20.0) // [25, 40) x [40, 60)
  let r_neg = @math.Rect::new(-100.0, -60.0, 40.0, 20.0) // [-100, -60) x [-60, -40)

  assert_true(index.upsert(id_left, r_left))
  assert_true(index.upsert(id_right, r_right))
  assert_true(index.upsert(id_overlap, r_overlap))
  assert_true(index.upsert(id_neg, r_neg))
  assert_true(index.validate_invariants())

  // Half-open top-left inclusion vs bottom/right exclusion
  assert_eq(
    sort_ids(index.query_point(@math.Vec2::new(10.0, 20.0))),
    sort_ids([id_left]),
  )
  // On shared vertical edge x = 30.0, y = 25.0: belongs strictly to r_right
  assert_eq(
    sort_ids(index.query_point(@math.Vec2::new(30.0, 25.0))),
    sort_ids([id_right]),
  )
  // On shared vertical edge inside overlap y = 45.0: hits r_right + r_overlap
  assert_eq(
    sort_ids(index.query_point(@math.Vec2::new(30.0, 45.0))),
    sort_ids([id_right, id_overlap]),
  )
  // Bottom edge y = 50.0 excludes r_left and r_right, still inside r_overlap
  assert_eq(
    sort_ids(index.query_point(@math.Vec2::new(30.0, 50.0))),
    sort_ids([id_overlap]),
  )
  // Outside all bounds
  assert_eq(index.query_point(@math.Vec2::new(50.0, 20.0)), [])
  assert_eq(index.query_point(@math.Vec2::new(10.0, 50.0)), [])
  // Negative coordinate containment
  assert_eq(
    sort_ids(index.query_point(@math.Vec2::new(-100.0, -60.0))),
    sort_ids([id_neg]),
  )
  assert_eq(index.query_point(@math.Vec2::new(-60.0, -40.0)), [])

  // query_rect: edge-touching query does NOT intersect r_left
  let touching_left = @math.Rect::new(0.0, 20.0, 10.0, 30.0) // [0, 10) x [20, 50)
  assert_eq(index.query_rect(touching_left), [])

  // Strictly overlapping query matches exact subset
  let probe = @math.Rect::new(28.0, 35.0, 5.0, 10.0) // [28, 33) x [35, 45)
  assert_eq(
    sort_ids(index.query_rect(probe)),
    sort_ids([id_left, id_right, id_overlap]),
  )

  // Empty query_rect short-circuits in O(1) with zero visited nodes
  assert_eq(index.query_rect(@math.Rect::empty()), [])
  assert_eq(index.last_query_visited_nodes(), 0)
  assert_eq(index.query_rect(@math.Rect::new(15.0, 25.0, 0.0, 10.0)), [])
  assert_eq(index.last_query_visited_nodes(), 0)

  // Callback variants match allocating variants identically
  let via_pt_each : Array[@math.SceneNodeId] = []
  index.query_point_each(@math.Vec2::new(27.0, 45.0), fn(id) {
    via_pt_each.push(id)
  })
  assert_eq(
    sort_ids(via_pt_each),
    sort_ids(index.query_point(@math.Vec2::new(27.0, 45.0))),
  )
  let via_rect_each : Array[@math.SceneNodeId] = []
  index.query_rect_each(probe, fn(id) { via_rect_each.push(id) })
  assert_eq(sort_ids(via_rect_each), sort_ids(index.query_rect(probe)))
}

///|
test "SpatialIndex randomized upsert/remove/move/query fuzzing matches brute-force oracle 100%" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let index = @spatial.SpatialIndex::new()
  let truth : Map[@math.SceneNodeId, @math.Rect] = Map([])
  let pool : Array[@math.SceneNodeId] = []
  for i = 0; i < 120; i = i + 1 {
    pool.push(arena.alloc(i))
  }

  let rng : Ref[UInt] = { val: 0xC0FFEE12U }
  for step = 0; step < 800; step = step + 1 {
    let op = rand_range_i32(rng, 100)
    let slot = rand_range_i32(rng, pool.length())
    let id = pool[slot]

    if op < 45 {
      // Upsert with random (possibly negative) non-empty rect
      let x = (rand_range_i32(rng, 1000) - 300).to_double()
      let y = (rand_range_i32(rng, 1000) - 300).to_double()
      let w = (rand_range_i32(rng, 120) + 1).to_double()
      let h = (rand_range_i32(rng, 120) + 1).to_double()
      let rect = @math.Rect::new(x, y, w, h)
      let prev = truth.get(id)
      let expected_changed = match prev {
        Some(old) => old != rect
        None => true
      }
      assert_eq(index.upsert(id, rect), expected_changed)
      truth[id] = rect
    } else if op < 55 {
      // Repeat unchanged upsert -> must short-circuit
      match truth.get(id) {
        Some(old) => {
          assert_false(index.upsert(id, old))
          assert_eq(index.last_update_visited_nodes(), 0)
        }
        None => {
          assert_false(index.upsert(id, @math.Rect::empty()))
          assert_eq(index.last_update_visited_nodes(), 0)
        }
      }
    } else if op < 70 {
      // Remove explicitly or via empty rect
      let existed = truth.contains(id)
      if op < 62 {
        assert_eq(index.remove(id), existed)
      } else {
        assert_eq(index.upsert(id, @math.Rect::empty()), existed)
      }
      if existed {
        truth.remove(id)
      }
    } else if op < 75 {
      // Recycle GenArena slot to exercise ABA safety
      if truth.contains(id) {
        assert_true(index.remove(id))
        truth.remove(id)
      }
      let _ = arena.remove(id)
      pool[slot] = arena.alloc(step)
    } else if op < 88 {
      // Point query oracle check
      let px = (rand_range_i32(rng, 1200) - 350).to_double()
      let py = (rand_range_i32(rng, 1200) - 350).to_double()
      let pt = @math.Vec2::new(px, py)
      assert_eq(
        sort_ids(index.query_point(pt)),
        sort_ids(brute_query_point(truth, pt)),
      )
    } else {
      // Rect query oracle check
      let qx = (rand_range_i32(rng, 1200) - 350).to_double()
      let qy = (rand_range_i32(rng, 1200) - 350).to_double()
      let qw = (rand_range_i32(rng, 250) + 1).to_double()
      let qh = (rand_range_i32(rng, 250) + 1).to_double()
      let q = @math.Rect::new(qx, qy, qw, qh)
      assert_eq(
        sort_ids(index.query_rect(q)),
        sort_ids(brute_query_rect(truth, q)),
      )
    }

    if step % 25 == 0 {
      assert_eq(index.active_count(), truth.length())
      assert_eq(index.root_bounds(), brute_union(truth))
      assert_true(index.validate_invariants())
    }
  }

  // Final verification and full teardown
  assert_eq(index.active_count(), truth.length())
  assert_eq(index.root_bounds(), brute_union(truth))
  assert_true(index.validate_invariants())

  let remaining : Array[@math.SceneNodeId] = []
  truth.each(fn(id, _r) { remaining.push(id) })
  for i = 0; i < remaining.length(); i = i + 1 {
    assert_true(index.remove(remaining[i]))
    if i % 10 == 0 {
      assert_true(index.validate_invariants())
    }
  }
  assert_true(index.is_empty())
  assert_eq(index.active_count(), 0)
  assert_true(index.root_bounds().is_empty())
  assert_eq(index.tree_height(), 0)
  assert_true(index.validate_invariants())
}

///|
test "SpatialIndex 10,000-node uniform grid achieves sublinear upsert/remove/query_rect and exact results (R-03)" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let index = @spatial.SpatialIndex::new()
  let ids : Array[@math.SceneNodeId] = Array(capacity=10000)
  let rects : Array[@math.Rect] = Array(capacity=10000)

  // 100 x 100 grid of 48x48 tiles spaced by 64px across [0, 6400) x [0, 6400)
  for row = 0; row < 100; row = row + 1 {
    for col = 0; col < 100; col = col + 1 {
      let id = arena.alloc(row * 100 + col)
      let rect = @math.Rect::new(
        (col * 64).to_double(),
        (row * 64).to_double(),
        48.0,
        48.0,
      )
      ids.push(id)
      rects.push(rect)
      assert_true(index.upsert(id, rect))
    }
  }

  assert_eq(index.active_count(), 10000)
  assert_true(index.tree_height() <= 24)
  assert_true(index.validate_invariants())

  // Local 64x64 viewport query in center: hits tile (50, 50) strictly
  let center_viewport = @math.Rect::new(
    (50 * 64).to_double(),
    (50 * 64).to_double(),
    64.0,
    64.0,
  )
  let center_hits = index.query_rect(center_viewport)
  let center_visited = index.last_query_visited_nodes()
  assert_eq(sort_ids(center_hits), sort_ids([ids[50 * 100 + 50]]))
  assert_true(center_visited > 0 && center_visited < 300)

  // Local 64x64 viewport straddling 4 adjacent tiles: (24,24), (24,25), (25,24), (25,25)
  let straddle_viewport = @math.Rect::new(
    (24 * 64 + 32).to_double(),
    (24 * 64 + 32).to_double(),
    64.0,
    64.0,
  )
  let straddle_hits = index.query_rect(straddle_viewport)
  let straddle_visited = index.last_query_visited_nodes()
  assert_eq(
    sort_ids(straddle_hits),
    sort_ids([
      ids[24 * 100 + 24],
      ids[24 * 100 + 25],
      ids[25 * 100 + 24],
      ids[25 * 100 + 25],
    ]),
  )
  assert_true(straddle_visited > 0 && straddle_visited < 300)

  // Local point query hits exact tile with sublinear visits
  let pt_hits = index.query_point(
    @math.Vec2::new((73 * 64 + 10).to_double(), (19 * 64 + 10).to_double()),
  )
  let pt_visited = index.last_query_visited_nodes()
  assert_eq(sort_ids(pt_hits), sort_ids([ids[19 * 100 + 73]]))
  assert_true(pt_visited > 0 && pt_visited < 200)

  // Local single-node upsert (small displacement) is strictly sublinear (< 200)
  let target_idx = 42 * 100 + 37
  let shifted = @math.Rect::new(
    (37 * 64 + 4).to_double(),
    (42 * 64 + 4).to_double(),
    48.0,
    48.0,
  )
  assert_true(index.upsert(ids[target_idx], shifted))
  let update_visited = index.last_update_visited_nodes()
  assert_true(update_visited > 0 && update_visited < 200)
  assert_eq(index.get_aabb(ids[target_idx]), Some(shifted))

  // Unchanged upsert short-circuits with 0 visits
  assert_false(index.upsert(ids[target_idx], shifted))
  assert_eq(index.last_update_visited_nodes(), 0)

  // Distant single-node upsert across the canvas is still sublinear (< 200)
  let far_pos = @math.Rect::new(9000.0, 9000.0, 48.0, 48.0)
  assert_true(index.upsert(ids[target_idx], far_pos))
  let far_visited = index.last_update_visited_nodes()
  assert_true(far_visited > 0 && far_visited < 200)
  assert_eq(
    sort_ids(index.query_rect(@math.Rect::new(8990.0, 8990.0, 64.0, 64.0))),
    sort_ids([ids[target_idx]]),
  )
  assert_true(index.last_query_visited_nodes() < 300)

  // Single-node remove is also sublinear (< 200) and preserves invariants
  assert_true(index.remove(ids[target_idx]))
  let remove_visited = index.last_update_visited_nodes()
  assert_true(remove_visited > 0 && remove_visited < 200)
  assert_eq(index.active_count(), 9999)
  assert_true(index.validate_invariants())
}

///|
test "SpatialIndex 10,000-node clustered distribution keeps upsert, remove, and 64x64 query_rect sublinear (R-03)" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let index = @spatial.SpatialIndex::new()
  let truth : Map[@math.SceneNodeId, @math.Rect] = Map([])
  let sample_ids : Array[@math.SceneNodeId] = []

  // 10 widely separated clusters x 1,000 nodes each (25 x 40 local sub-grid)
  for cluster = 0; cluster < 10; cluster = cluster + 1 {
    let base_x = (cluster * 12000).to_double()
    let base_y = (cluster % 3 * 15000).to_double()
    for i = 0; i < 1000; i = i + 1 {
      let row = i / 40
      let col = i % 40
      let id = arena.alloc(cluster * 1000 + i)
      let rect = @math.Rect::new(
        base_x + (col * 40).to_double(),
        base_y + (row * 40).to_double(),
        32.0,
        32.0,
      )
      assert_true(index.upsert(id, rect))
      truth[id] = rect
      if i == 500 {
        sample_ids.push(id)
      }
    }
  }

  assert_eq(index.active_count(), 10000)
  assert_true(index.tree_height() <= 24)
  assert_true(index.validate_invariants())

  // Query 64x64 inside cluster 6
  let c6_x = (6 * 12000 + 20 * 40).to_double()
  let c6_y = (6 % 3 * 15000 + 12 * 40).to_double()
  let local_vp = @math.Rect::new(c6_x, c6_y, 64.0, 64.0)
  let hits = index.query_rect(local_vp)
  let visited = index.last_query_visited_nodes()
  assert_eq(sort_ids(hits), sort_ids(brute_query_rect(truth, local_vp)))
  assert_true(hits.length() >= 1)
  assert_true(visited > 0 && visited < 300)

  // Query 64x64 in empty void between clusters prunes aggressively
  let void_vp = @math.Rect::new(6000.0, 6000.0, 64.0, 64.0)
  assert_eq(index.query_rect(void_vp), [])
  assert_true(index.last_query_visited_nodes() < 100)

  // Local upsert and remove inside cluster 6
  let target = sample_ids[6]
  let moved = @math.Rect::new(c6_x + 5.0, c6_y + 5.0, 32.0, 32.0)
  assert_true(index.upsert(target, moved))
  assert_true(index.last_update_visited_nodes() < 200)
  assert_true(index.remove(target))
  assert_true(index.last_update_visited_nodes() < 200)
  assert_eq(index.active_count(), 9999)
  assert_true(index.validate_invariants())
}

///|
test "SpatialIndex resists degeneration under 10,000 identical overlapping AABBs and sorted insertions" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let index = @spatial.SpatialIndex::new()
  let ids : Array[@math.SceneNodeId] = Array(capacity=10000)
  let shared = @math.Rect::new(100.0, 100.0, 80.0, 60.0)

  // 10,000 completely overlapping identical boxes (worst-case SAH cost tie)
  for i = 0; i < 10000; i = i + 1 {
    let id = arena.alloc(i)
    ids.push(id)
    assert_true(index.upsert(id, shared))
  }
  assert_eq(index.active_count(), 10000)
  assert_true(index.tree_height() <= 24)
  assert_true(index.validate_invariants())

  // Single upsert and remove remain strictly sublinear despite full overlap
  assert_true(index.upsert(ids[5000], @math.Rect::new(102.0, 102.0, 80.0, 60.0)))
  assert_true(index.last_update_visited_nodes() < 200)
  assert_true(index.remove(ids[5000]))
  assert_true(index.last_update_visited_nodes() < 200)

  // Disjoint 64x64 query prunes at root in 1 visit
  assert_eq(index.query_rect(@math.Rect::new(500.0, 500.0, 64.0, 64.0)), [])
  assert_eq(index.last_query_visited_nodes(), 1)
  assert_true(index.validate_invariants())

  // Monotonically sorted insertion along +X also stays balanced
  index.clear()
  let sorted_ids : Array[@math.SceneNodeId] = Array(capacity=2000)
  for i = 0; i < 2000; i = i + 1 {
    let id = arena.alloc(20000 + i)
    sorted_ids.push(id)
    assert_true(
      index.upsert(id, @math.Rect::new((i * 20).to_double(), 0.0, 16.0, 16.0)),
    )
  }
  assert_eq(index.active_count(), 2000)
  assert_true(index.tree_height() <= 20)
  assert_true(
    index.upsert(sorted_ids[1000], @math.Rect::new(20005.0, 2.0, 16.0, 16.0)),
  )
  assert_true(index.last_update_visited_nodes() < 150)
  let hit = index.query_rect(@math.Rect::new(10000.0, 0.0, 64.0, 64.0))
  assert_true(hit.length() >= 3)
  assert_true(index.last_query_visited_nodes() < 150)
  assert_true(index.validate_invariants())
}

///|
test "SpatialIndex 10,000-node random canvas with dynamic churn and far outlier preserves sublinear visits" {
  let arena : @math.GenArena[Int32] = @math.GenArena::new()
  let index = @spatial.SpatialIndex::new()
  let truth : Map[@math.SceneNodeId, @math.Rect] = Map([])
  let ids : Array[@math.SceneNodeId] = Array(capacity=10000)
  let rng : Ref[UInt] = { val: 0x1234_5678U }

  // 10,000 scattered widgets across [0, 20000) x [0, 20000)
  for i = 0; i < 10000; i = i + 1 {
    let id = arena.alloc(i)
    let x = rand_range_i32(rng, 19900).to_double()
    let y = rand_range_i32(rng, 19900).to_double()
    let w = (rand_range_i32(rng, 60) + 8).to_double()
    let h = (rand_range_i32(rng, 60) + 8).to_double()
    let rect = @math.Rect::new(x, y, w, h)
    ids.push(id)
    assert_true(index.upsert(id, rect))
    truth[id] = rect
  }

  assert_eq(index.active_count(), 10000)
  assert_true(index.tree_height() <= 24)
  assert_true(index.validate_invariants())

  // 100 dynamic moves + 1 far outlier move: all remain sublinear (< 200)
  for step = 0; step < 100; step = step + 1 {
    let idx = rand_range_i32(rng, 10000)
    let id = ids[idx]
    let x = rand_range_i32(rng, 19900).to_double()
    let y = rand_range_i32(rng, 19900).to_double()
    let rect = @math.Rect::new(x, y, 32.0, 24.0)
    let _ = index.upsert(id, rect)
    assert_true(index.last_update_visited_nodes() < 200)
    truth[id] = rect
  }

  // Move one node to a far outlier position and verify local queries inside main canvas stay sublinear
  let outlier_id = ids[0]
  let outlier_rect = @math.Rect::new(250000.0, 250000.0, 32.0, 32.0)
  assert_true(index.upsert(outlier_id, outlier_rect))
  assert_true(index.last_update_visited_nodes() < 200)
  truth[outlier_id] = outlier_rect

  // 10 local 64x64 viewport queries across the canvas: exact match + sublinear (< 300)
  for q = 0; q < 10; q = q + 1 {
    let qx = rand_range_i32(rng, 19900).to_double()
    let qy = rand_range_i32(rng, 19900).to_double()
    let region = @math.Rect::new(qx, qy, 64.0, 64.0)
    let got = index.query_rect(region)
    let visited = index.last_query_visited_nodes()
    assert_eq(sort_ids(got), sort_ids(brute_query_rect(truth, region)))
    assert_true(visited > 0 && visited < 300)
  }

  assert_true(index.validate_invariants())
}
