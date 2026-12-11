///|
fn total_area(rects : Array[@math.Rect]) -> Double {
  let mut sum = 0.0
  for i = 0; i < rects.length(); i = i + 1 {
    sum = sum + rects[i].area()
  }
  sum
}

///|
fn assert_full_coverage(
  inputs : Array[@math.Rect],
  outputs : Array[@math.Rect],
  viewport : @math.Rect?,
) -> Unit raise {
  for i = 0; i < inputs.length(); i = i + 1 {
    let raw = inputs[i]
    if raw.is_empty() {
      continue
    }
    let expected = match viewport {
      Some(vp) => raw.intersection(vp)
      None => raw
    }
    if expected.is_empty() {
      continue
    }
    let mut covered = false
    for j = 0; j < outputs.length(); j = j + 1 {
      if outputs[j].contains_rect(expected) {
        covered = true
        break
      }
    }
    assert_true(covered)
  }
}

///|
fn assert_sorted_and_valid(
  outputs : Array[@math.Rect],
  viewport : @math.Rect?,
) -> Unit raise {
  for i = 0; i < outputs.length(); i = i + 1 {
    let r = outputs[i]
    assert_false(r.is_empty())
    match viewport {
      Some(vp) => assert_true(vp.contains_rect(r))
      None => ()
    }
    if i > 0 {
      let prev = outputs[i - 1]
      let ordered = prev.min_x() < r.min_x() ||
        (prev.min_x() == r.min_x() && prev.min_y() < r.min_y()) ||
        (
          prev.min_x() == r.min_x() &&
          prev.min_y() == r.min_y() &&
          prev.max_x() < r.max_x()
        ) ||
        (
          prev.min_x() == r.min_x() &&
          prev.min_y() == r.min_y() &&
          prev.max_x() == r.max_x() &&
          prev.max_y() <= r.max_y()
        )
      assert_true(ordered)
    }
    for j = i + 1; j < outputs.length(); j = j + 1 {
      assert_false(r.intersects(outputs[j]))
      assert_false(r.contains_rect(outputs[j]))
      assert_false(outputs[j].contains_rect(r))
    }
  }
}

///|
fn dmg_lcg_next(state : Ref[UInt]) -> UInt {
  state.val = state.val * 1664525U + 1013904223U
  state.val
}

///|
fn dmg_rand_i32(state : Ref[UInt], bound : Int32) -> Int32 {
  let v = (dmg_lcg_next(state) >> 8).reinterpret_as_int()
  let m = v % bound
  if m < 0 {
    m + bound
  } else {
    m
  }
}

///|
test "DamageConfig defaults, sanitization, builders, and Eq without NaN or negative zero" {
  let def = @spatial.DamageConfig::default()
  assert_true(def.max_rects() >= 8)
  assert_eq(def.max_rects(), 16)
  assert_eq(def.bloat_limit(), 1.25)
  assert_eq(def.slack(), 64.0)

  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  let neg_zero = -0.0

  let c_nan = @spatial.DamageConfig::new(0, nan, nan)
  let c_inf = @spatial.DamageConfig::new(-42, pos_inf, neg_inf)
  let c_low = @spatial.DamageConfig::new(-2147483648, 0.5, neg_zero)
  let c_canon = @spatial.DamageConfig::new(1, 1.0, 0.0)

  assert_eq(c_nan, c_canon)
  assert_eq(c_inf, c_canon)
  assert_eq(c_low, c_canon)
  assert_eq(c_nan.max_rects(), 1)
  assert_eq(c_nan.bloat_limit(), 1.0)
  assert_eq(c_nan.slack(), 0.0)
  // Verify canonical +0.0 (not -0.0) via reciprocal sign
  assert_true(1.0 / c_low.slack() > 0.0)
  assert_true(1.0 / c_nan.slack() > 0.0)

  let built = def
    .with_max_rects(8)
    .with_bloat_limit(1.5)
    .with_slack(128.0)
  assert_eq(built.max_rects(), 8)
  assert_eq(built.bloat_limit(), 1.5)
  assert_eq(built.slack(), 128.0)
  assert_eq(built, @spatial.DamageConfig::new(8, 1.5, 128.0))

  // Builders also sanitize invalid inputs
  let sanitized = built
    .with_max_rects(-3)
    .with_bloat_limit(neg_inf)
    .with_slack(-12.5)
  assert_eq(sanitized, c_canon)
}

///|
test "DamageTracker static frames, empty inputs, empty viewport, and off-screen clipping" {
  let tracker = @spatial.DamageTracker::new()
  let vp = @math.Rect::new(0.0, 0.0, 1920.0, 1080.0)

  assert_eq(tracker.config(), @spatial.DamageConfig::default())
  assert_true(tracker.is_empty())
  assert_false(tracker.is_full_viewport())
  assert_eq(tracker.pending_count(), 0)
  assert_eq(tracker.flush(), [])
  assert_eq(tracker.flush(viewport=vp), [])

  // Empty rectangles (including NaN / non-positive constructed rects) and equal transitions produce zero damage
  let nan_rect = @math.Rect::new(0.0 / 0.0, 10.0, 20.0, 20.0)
  let neg_rect = @math.Rect::new(10.0, 10.0, -5.0, 20.0)
  tracker.record_dirty_rect(@math.Rect::empty())
  tracker.record_dirty_rect(nan_rect)
  tracker.record_removal(@math.Rect::empty())
  tracker.record_removal(neg_rect)
  tracker.record_transition(None, None)
  tracker.record_transition(None, Some(@math.Rect::empty()))
  tracker.record_transition(Some(@math.Rect::empty()), None)
  tracker.record_transition(Some(nan_rect), Some(neg_rect))
  let steady = @math.Rect::new(100.0, 100.0, 80.0, 40.0)
  tracker.record_transition(Some(steady), Some(steady))
  assert_true(tracker.is_empty())
  assert_eq(tracker.pending_count(), 0)
  assert_eq(tracker.flush(viewport=vp), [])

  // Optional viewport forwarding syntax `viewport?=`
  let opt_none : @math.Rect? = None
  let opt_vp : @math.Rect? = Some(vp)
  assert_eq(tracker.flush(viewport?=opt_none), [])
  assert_eq(tracker.flush(viewport?=opt_vp), [])

  // Changes strictly outside viewport (including edge-touching) drop to []
  tracker.record_dirty_rect(@math.Rect::new(-100.0, 10.0, 100.0, 50.0))
  tracker.record_dirty_rect(@math.Rect::new(1920.0, 10.0, 40.0, 50.0))
  tracker.record_dirty_rect(@math.Rect::new(50.0, -30.0, 100.0, 30.0))
  tracker.record_dirty_rect(@math.Rect::new(50.0, 1080.0, 100.0, 30.0))
  tracker.record_transition(
    Some(@math.Rect::new(2500.0, 100.0, 40.0, 40.0)),
    Some(@math.Rect::new(2600.0, 200.0, 40.0, 40.0)),
  )
  assert_false(tracker.is_empty())
  assert_eq(tracker.pending_count(), 6)
  assert_eq(tracker.flush(viewport=vp), [])
  // State must be cleared after flush
  assert_true(tracker.is_empty())
  assert_false(tracker.is_full_viewport())
  assert_eq(tracker.pending_count(), 0)

  // Empty viewport returns [] and still clears all state including full_viewport
  tracker.record_dirty_rect(@math.Rect::new(10.0, 10.0, 50.0, 50.0))
  tracker.mark_full_viewport()
  assert_false(tracker.is_empty())
  assert_true(tracker.is_full_viewport())
  assert_eq(tracker.flush(viewport=@math.Rect::empty()), [])
  assert_true(tracker.is_empty())
  assert_false(tracker.is_full_viewport())
  assert_eq(tracker.pending_count(), 0)
}

///|
test "DamageTracker transitions, removals, partial viewport clipping, and full viewport" {
  let tracker = @spatial.DamageTracker::new()
  let vp = @math.Rect::new(0.0, 0.0, 1000.0, 800.0)

  // Appear: None -> Some(r)
  let appear = @math.Rect::new(20.0, 20.0, 30.0, 30.0)
  tracker.record_transition(None, Some(appear))
  assert_eq(tracker.pending_count(), 1)
  assert_eq(tracker.flush(viewport=vp), [appear])
  assert_true(tracker.is_empty())

  // Disappear: Some(r) -> None and Some(r) -> Some(empty)
  let hide_a = @math.Rect::new(40.0, 40.0, 20.0, 20.0)
  let hide_b = @math.Rect::new(800.0, 600.0, 20.0, 20.0)
  tracker.record_transition(Some(hide_a), None)
  tracker.record_transition(Some(hide_b), Some(@math.Rect::empty()))
  let hidden_out = tracker.flush(viewport=vp)
  assert_eq(hidden_out, [hide_a, hide_b])

  // Move far apart covers both old and new regions as 2 distinct rects
  let old_pos = @math.Rect::new(10.0, 10.0, 20.0, 20.0)
  let new_pos = @math.Rect::new(900.0, 700.0, 20.0, 20.0)
  tracker.record_transition(Some(old_pos), Some(new_pos))
  assert_eq(tracker.flush(viewport=vp), [old_pos, new_pos])

  // Shrink covers old larger region (preventing ghost border pixels)
  let big = @math.Rect::new(200.0, 200.0, 100.0, 100.0)
  let small = @math.Rect::new(220.0, 220.0, 40.0, 40.0)
  tracker.record_transition(Some(big), Some(small))
  assert_eq(tracker.flush(viewport=vp), [big])

  // Removal tombstone + partial viewport clipping
  let straddle = @math.Rect::new(-25.0, 750.0, 60.0, 80.0)
  tracker.record_removal(straddle)
  let clipped_out = tracker.flush(viewport=vp)
  assert_eq(clipped_out, [@math.Rect::new(0.0, 750.0, 35.0, 50.0)])

  // mark_full_viewport makes is_empty() false (L-02) and emits [vp] when viewport given
  tracker.mark_full_viewport()
  assert_false(tracker.is_empty())
  assert_true(tracker.is_full_viewport())
  assert_eq(tracker.pending_count(), 0)
  assert_eq(tracker.flush(viewport=vp), [vp])
  assert_true(tracker.is_empty())
  assert_false(tracker.is_full_viewport())

  // mark_full_viewport preserves pending rects when flushed without viewport (D-04)
  let r1 = @math.Rect::new(10.0, 10.0, 20.0, 20.0)
  tracker.record_dirty_rect(r1)
  tracker.mark_full_viewport()
  assert_eq(tracker.flush(), [r1])
  assert_true(tracker.is_empty())
  assert_false(tracker.is_full_viewport())

  // mark_full_viewport with no pending rects and no viewport returns [] and resets
  tracker.mark_full_viewport()
  assert_eq(tracker.flush(), [])
  assert_true(tracker.is_empty())
  assert_false(tracker.is_full_viewport())

  // Non-zero-origin viewport clipping & full viewport
  let sub_vp = @math.Rect::new(100.0, 50.0, 800.0, 600.0)
  tracker.record_dirty_rect(@math.Rect::new(0.0, 50.0, 100.0, 100.0)) // left-touching outside
  tracker.record_dirty_rect(@math.Rect::new(80.0, 40.0, 50.0, 40.0)) // straddles top-left
  assert_eq(
    tracker.flush(viewport=sub_vp),
    [@math.Rect::new(100.0, 50.0, 30.0, 30.0)],
  )
  tracker.mark_full_viewport()
  assert_eq(tracker.flush(viewport=sub_vp), [sub_vp])

  // clear() discards both pending and full_viewport
  tracker.record_dirty_rect(r1)
  tracker.mark_full_viewport()
  tracker.clear()
  assert_true(tracker.is_empty())
  assert_false(tracker.is_full_viewport())
  assert_eq(tracker.pending_count(), 0)
  assert_eq(tracker.flush(viewport=vp), [])
}

///|
test "DamageTracker 4K dual-corner micro-updates stay 2 independent rects under 1000 px^2" {
  let viewport_4k = @math.Rect::new(0.0, 0.0, 3840.0, 2160.0)
  let caret = @math.Rect::new(10.0, 10.0, 2.0, 18.0)
  let badge = @math.Rect::new(3800.0, 2130.0, 16.0, 16.0)

  // Direct dirty rect submission
  let tracker = @spatial.DamageTracker::new()
  tracker.record_dirty_rect(badge)
  tracker.record_dirty_rect(caret)
  let dirty = tracker.flush(viewport=viewport_4k)
  assert_eq(dirty.length(), 2)
  assert_eq(dirty, [caret, badge])
  let area = total_area(dirty)
  assert_eq(area, 292.0)
  assert_true(area < 1000.0)
  assert_true(tracker.is_empty())

  // Same 4K corners via transitions (appear + appear)
  tracker.record_transition(None, Some(caret))
  tracker.record_transition(None, Some(badge))
  let dirty2 = tracker.flush(viewport=viewport_4k)
  assert_eq(dirty2.length(), 2)
  assert_eq(dirty2, [caret, badge])
  assert_true(total_area(dirty2) < 1000.0)

  // Top-left burst (32 distinct micro-rects) + isolated bottom-right 4K badge:
  // bounded compression merges inside top-left cluster and preserves isolated badge
  let burst_inputs : Array[@math.Rect] = []
  for gy = 0; gy < 8; gy = gy + 1 {
    for gx = 0; gx < 4; gx = gx + 1 {
      let r = @math.Rect::new(
        (gx * 80 + 10).to_double(),
        (gy * 80 + 10).to_double(),
        12.0,
        12.0,
      )
      burst_inputs.push(r)
      tracker.record_dirty_rect(r)
    }
  }
  burst_inputs.push(badge)
  tracker.record_dirty_rect(badge)
  let burst_out = tracker.flush(viewport=viewport_4k)
  assert_true(burst_out.length() <= 16)
  assert_sorted_and_valid(burst_out, Some(viewport_4k))
  assert_full_coverage(burst_inputs, burst_out, Some(viewport_4k))
  // Bottom-right badge must NOT be merged with top-left cluster into a 4K full-screen box
  let mut badge_isolated = false
  for i = 0; i < burst_out.length(); i = i + 1 {
    if burst_out[i] == badge {
      badge_isolated = true
    }
  }
  assert_true(badge_isolated)
  assert_true(total_area(burst_out) < 200000.0)
}

///|
test "DamageTracker controlled bloat threshold, cascading coalescing, and order independence" {
  // Strict zero-bloat config (bloat_limit=1.0, slack=0.0):
  // - overlapping rects still merge
  // - exact edge-sharing equal-height rects merge (zero waste)
  // - edge-sharing unequal-height rects stay separate (positive waste)
  // - disjoint rects with even 1px gap stay separate
  let strict = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(16, 1.0, 0.0),
  )

  // Overlapping
  strict.record_dirty_rect(@math.Rect::new(0.0, 0.0, 20.0, 20.0))
  strict.record_dirty_rect(@math.Rect::new(10.0, 10.0, 20.0, 20.0))
  assert_eq(strict.flush(), [@math.Rect::new(0.0, 0.0, 30.0, 30.0)])

  // Equal-height edge touching (zero bloat)
  strict.record_dirty_rect(@math.Rect::new(0.0, 0.0, 10.0, 20.0))
  strict.record_dirty_rect(@math.Rect::new(10.0, 0.0, 15.0, 20.0))
  assert_eq(strict.flush(), [@math.Rect::new(0.0, 0.0, 25.0, 20.0)])

  // Unequal-height edge touching (would waste 10x10 = 100)
  let left_short = @math.Rect::new(0.0, 0.0, 10.0, 10.0)
  let right_tall = @math.Rect::new(10.0, 0.0, 10.0, 20.0)
  strict.record_dirty_rect(left_short)
  strict.record_dirty_rect(right_tall)
  assert_eq(strict.flush(), [left_short, right_tall])

  // Exact bloat_limit + slack boundary check:
  // a = (0, 0, 10, 10) area 100; b = (15, 0, 10, 10) area 100 -> union = 25x10 = 250
  // threshold with bloat=1.2, slack=10 -> 200*1.2 + 10 = 250 (exact <= merges!)
  let at_limit = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(16, 1.2, 10.0),
  )
  at_limit.record_dirty_rect(@math.Rect::new(0.0, 0.0, 10.0, 10.0))
  at_limit.record_dirty_rect(@math.Rect::new(15.0, 0.0, 10.0, 10.0))
  assert_eq(at_limit.flush(), [@math.Rect::new(0.0, 0.0, 25.0, 10.0)])

  // Just below threshold (slack=9.0 -> threshold=249 < 250) stays separate
  let below_limit = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(16, 1.2, 9.0),
  )
  let a = @math.Rect::new(0.0, 0.0, 10.0, 10.0)
  let b = @math.Rect::new(15.0, 0.0, 10.0, 10.0)
  below_limit.record_dirty_rect(a)
  below_limit.record_dirty_rect(b)
  assert_eq(below_limit.flush(), [a, b])

  // Cascading merge via bridging rectangle
  let cascade = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(16, 1.0, 0.0),
  )
  cascade.record_dirty_rect(@math.Rect::new(0.0, 0.0, 10.0, 10.0))
  cascade.record_dirty_rect(@math.Rect::new(20.0, 0.0, 10.0, 10.0))
  cascade.record_dirty_rect(@math.Rect::new(10.0, 0.0, 10.0, 10.0))
  assert_eq(cascade.flush(), [@math.Rect::new(0.0, 0.0, 30.0, 10.0)])

  // Cascading merge via bridging rectangle arriving after 40 separated bars (> work_cap=32)
  let bridge = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(16, 1.0, 0.0),
  )
  for k = 0; k < 40; k = k + 1 {
    bridge.record_dirty_rect(
      @math.Rect::new(0.0, (k * 40).to_double(), 20.0, 10.0),
    )
  }
  // Vertical bar at x=10 arrives last in sorted (min_x, min_y) order and overlaps all 40 bars
  bridge.record_dirty_rect(@math.Rect::new(10.0, 0.0, 5.0, 1570.0))
  assert_eq(bridge.flush(), [@math.Rect::new(0.0, 0.0, 20.0, 1570.0)])

  // Order independence across forward, reverse, duplicated, and shuffled permutations
  let base : Array[@math.Rect] = [
    @math.Rect::new(10.0, 10.0, 20.0, 20.0),
    @math.Rect::new(25.0, 15.0, 20.0, 20.0),
    @math.Rect::new(400.0, 50.0, 15.0, 15.0),
    @math.Rect::new(418.0, 50.0, 15.0, 15.0),
    @math.Rect::new(900.0, 700.0, 30.0, 10.0),
    @math.Rect::new(905.0, 702.0, 10.0, 5.0),
    @math.Rect::new(1200.0, 80.0, 12.0, 12.0),
    @math.Rect::new(10.0, 10.0, 20.0, 20.0),
    @math.Rect::new(50.0, 600.0, 40.0, 30.0),
    @math.Rect::new(650.0, 300.0, 25.0, 25.0),
  ]
  let t1 = @spatial.DamageTracker::new()
  for i = 0; i < base.length(); i = i + 1 {
    t1.record_dirty_rect(base[i])
  }
  let out_fwd = t1.flush()

  let t2 = @spatial.DamageTracker::new()
  for i = base.length() - 1; i >= 0; i = i - 1 {
    t2.record_dirty_rect(base[i])
  }
  let out_rev = t2.flush()
  assert_eq(out_rev, out_fwd)

  // Deterministic shuffled permutation
  let shuffled = base.copy()
  let rng : Ref[UInt] = { val: 0x12345678U }
  for i = shuffled.length() - 1; i > 0; i = i - 1 {
    let j = dmg_rand_i32(rng, i + 1)
    let tmp = shuffled[i]
    shuffled[i] = shuffled[j]
    shuffled[j] = tmp
  }
  let t3 = @spatial.DamageTracker::new()
  for i = 0; i < shuffled.length(); i = i + 1 {
    t3.record_dirty_rect(shuffled[i])
  }
  assert_eq(t3.flush(), out_fwd)
}

///|
test "DamageTracker bounded max_rects minimum-waste compression and randomized full coverage" {
  // Exact minimum-waste selection check:
  // r0 = (0, 0, 10, 10), r1 = (30, 0, 10, 10) -> gap 20, waste = 200
  // r2 = (500, 500, 10, 10) -> huge waste with r0 or r1 (~250,000)
  // With max_rects=2 and strict bloat=1.0, slack=0.0, must merge (r0, r1) and keep r2!
  let r0 = @math.Rect::new(0.0, 0.0, 10.0, 10.0)
  let r1 = @math.Rect::new(30.0, 0.0, 10.0, 10.0)
  let r2 = @math.Rect::new(500.0, 500.0, 10.0, 10.0)
  let t = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(2, 1.0, 0.0),
  )
  t.record_dirty_rect(r2)
  t.record_dirty_rect(r0)
  t.record_dirty_rect(r1)
  assert_eq(t.flush(), [@math.Rect::new(0.0, 0.0, 40.0, 10.0), r2])

  // max_rects=1 merges everything into exact single bounding union
  let t1 = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(1, 1.0, 0.0),
  )
  t1.record_dirty_rect(r0)
  t1.record_dirty_rect(r2)
  assert_eq(t1.flush(), [r0.union(r2)])

  // Randomized multi-frame coverage and bounded-count fuzz across configs
  let rng : Ref[UInt] = { val: 0xC0FFEE42U }
  let vp = @math.Rect::new(0.0, 0.0, 1920.0, 1080.0)
  let caps : Array[Int32] = [1, 2, 4, 8, 16]
  for ci = 0; ci < caps.length(); ci = ci + 1 {
    let cap = caps[ci]
    let tracker = @spatial.DamageTracker::new(
      config=@spatial.DamageConfig::new(cap, 1.25, 64.0),
    )
    for _frame = 0; _frame < 8; _frame = _frame + 1 {
      let count = 25 + dmg_rand_i32(rng, 60)
      let inputs : Array[@math.Rect] = Array(capacity=count)
      for k = 0; k < count; k = k + 1 {
        let x = (dmg_rand_i32(rng, 2200) - 140).to_double()
        let y = (dmg_rand_i32(rng, 1300) - 110).to_double()
        let w = (1 + dmg_rand_i32(rng, 80)).to_double()
        let h = (1 + dmg_rand_i32(rng, 80)).to_double()
        let r = @math.Rect::new(x, y, w, h)
        inputs.push(r)
        tracker.record_dirty_rect(r)
      }
      let out = tracker.flush(viewport=vp)
      assert_true(out.length() <= cap)
      assert_sorted_and_valid(out, Some(vp))
      assert_full_coverage(inputs, out, Some(vp))
      assert_true(tracker.is_empty())
      assert_eq(tracker.pending_count(), 0)
    }
  }
}

///|
test "DamageTracker high-volume 1200 scattered rects, negative coords, and extreme bounds" {
  let vp = @math.Rect::new(0.0, 0.0, 3840.0, 2160.0)
  let rng : Ref[UInt] = { val: 0x9E3779B9U }
  let inputs : Array[@math.Rect] = Array(capacity=1200)
  for i = 0; i < 1200; i = i + 1 {
    let x = dmg_rand_i32(rng, 3800).to_double()
    let y = dmg_rand_i32(rng, 2120).to_double()
    let w = (4 + dmg_rand_i32(rng, 24)).to_double()
    let h = (4 + dmg_rand_i32(rng, 24)).to_double()
    inputs.push(@math.Rect::new(x, y, w, h))
  }

  let t_fwd = @spatial.DamageTracker::new()
  for i = 0; i < inputs.length(); i = i + 1 {
    t_fwd.record_dirty_rect(inputs[i])
  }
  let out_fwd = t_fwd.flush(viewport=vp)
  assert_true(out_fwd.length() >= 1 && out_fwd.length() <= 16)
  assert_sorted_and_valid(out_fwd, Some(vp))
  assert_full_coverage(inputs, out_fwd, Some(vp))
  assert_true(t_fwd.is_empty())

  // Reverse input order produces identical bounded output
  let t_rev = @spatial.DamageTracker::new()
  for i = inputs.length() - 1; i >= 0; i = i - 1 {
    t_rev.record_dirty_rect(inputs[i])
  }
  assert_eq(t_rev.flush(viewport=vp), out_fwd)

  // Negative canvas coordinates (infinite canvas panned to negative space)
  let neg_vp = @math.Rect::new(-10000.0, -5000.0, 2000.0, 1200.0)
  let neg_a = @math.Rect::new(-9950.0, -4950.0, 20.0, 20.0)
  let neg_b = @math.Rect::new(-8050.0, -3850.0, 20.0, 20.0)
  let t_neg = @spatial.DamageTracker::new()
  t_neg.record_dirty_rect(neg_b)
  t_neg.record_dirty_rect(neg_a)
  assert_eq(t_neg.flush(viewport=neg_vp), [neg_a, neg_b])

  // Very large max_rects (Int32 max) must not overflow work_cap
  let t_huge_cap = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(2147483647, 1.0, 0.0),
  )
  t_huge_cap.record_dirty_rect(@math.Rect::new(0.0, 0.0, 10.0, 10.0))
  t_huge_cap.record_dirty_rect(@math.Rect::new(100.0, 0.0, 10.0, 10.0))
  assert_eq(t_huge_cap.flush().length(), 2)

  // Pathological huge coordinates whose union overflows Double width must not drop valid rects
  let far_neg = @math.Rect::new(-1.0e308, 0.0, 100.0, 100.0)
  let far_pos = @math.Rect::new(1.0e308, 0.0, 100.0, 100.0)
  let t_overflow = @spatial.DamageTracker::new(
    config=@spatial.DamageConfig::new(1, 1.0, 0.0),
  )
  t_overflow.record_dirty_rect(far_neg)
  t_overflow.record_dirty_rect(far_pos)
  let out_overflow = t_overflow.flush()
  assert_eq(out_overflow.length(), 2)
  assert_full_coverage([far_neg, far_pos], out_overflow, None)
}
