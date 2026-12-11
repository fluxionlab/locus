///|
test "Rect empty canonicalization and non-finite/overflow guards" {
  let empty = @math.Rect::empty()
  assert_true(empty.is_empty())
  assert_eq(empty.x(), 0.0)
  assert_eq(empty.y(), 0.0)
  assert_eq(empty.width(), 0.0)
  assert_eq(empty.height(), 0.0)
  assert_eq(empty.area(), 0.0)
  assert_eq(empty.perimeter(), 0.0)

  let nan = @double.not_a_number
  let inf = @double.infinity
  let ninf = @double.neg_infinity

  assert_eq(@math.Rect::new(10.0, 20.0, 0.0, 30.0), empty)
  assert_eq(@math.Rect::new(10.0, 20.0, 30.0, 0.0), empty)
  assert_eq(@math.Rect::new(10.0, 20.0, -5.0, 30.0), empty)
  assert_eq(@math.Rect::new(10.0, 20.0, 30.0, -1.0), empty)
  assert_eq(@math.Rect::new(nan, 0.0, 10.0, 10.0), empty)
  assert_eq(@math.Rect::new(0.0, inf, 10.0, 10.0), empty)
  assert_eq(@math.Rect::new(0.0, 0.0, ninf, 10.0), empty)
  // x + width overflow to infinity
  assert_eq(@math.Rect::new(1.0e308, 0.0, 1.0e308, 10.0), empty)

  // from_ltrb inverted, degenerate, and overflow
  assert_eq(@math.Rect::from_ltrb(20.0, 0.0, 10.0, 10.0), empty)
  assert_eq(@math.Rect::from_ltrb(10.0, 5.0, 10.0, 20.0), empty)
  assert_eq(@math.Rect::from_ltrb(-1.0e308, 0.0, 1.0e308, 10.0), empty)
  assert_eq(@math.Rect::from_ltrb(nan, 0.0, 10.0, 10.0), empty)

  // -0.0 origin canonicalized to +0.0
  let r0 = @math.Rect::new(-0.0, -0.0, 10.0, 20.0)
  assert_eq(r0.x().reinterpret_as_int64(), 0L)
  assert_eq(r0.y().reinterpret_as_int64(), 0L)
  assert_eq(r0, @math.Rect::new(0.0, 0.0, 10.0, 20.0))
}

///|
test "Rect union treats empty as strict identity including negative coordinates" {
  let empty = @math.Rect::empty()
  let neg = @math.Rect::new(-250.0, -120.0, 40.0, 30.0)

  assert_eq(empty.union(empty), empty)
  assert_eq(empty.union(neg), neg)
  assert_eq(neg.union(empty), neg)
  // Confirm bounds were never pulled toward (0, 0)
  assert_eq(neg.union(empty).max_x(), -210.0)
  assert_eq(neg.union(empty).max_y(), -90.0)

  let neg2 = @math.Rect::new(-400.0, -80.0, 50.0, 20.0)
  let joined = neg.union(neg2)
  assert_eq(joined, @math.Rect::from_ltrb(-400.0, -120.0, -210.0, -60.0))
}

///|
test "Rect half-open contains_point, intersection, intersects, and contains_rect" {
  let empty = @math.Rect::empty()
  let r = @math.Rect::new(10.0, 20.0, 30.0, 40.0)

  // Half-open [10, 40) x [20, 60)
  assert_true(r.contains_point(@math.Vec2::new(10.0, 20.0)))
  assert_true(r.contains_point(@math.Vec2::new(25.0, 40.0)))
  assert_true(r.contains_point(@math.Vec2::new(39.999999, 59.999999)))
  assert_false(r.contains_point(@math.Vec2::new(40.0, 20.0)))
  assert_false(r.contains_point(@math.Vec2::new(10.0, 60.0)))
  assert_false(r.contains_point(@math.Vec2::new(40.0, 60.0)))
  assert_false(r.contains_point(@math.Vec2::new(9.999999, 20.0)))
  assert_false(empty.contains_point(@math.Vec2::zero()))

  // Edge-touching rectangles do not intersect under half-open semantics
  let right_touch = @math.Rect::new(40.0, 20.0, 10.0, 40.0)
  assert_false(r.intersects(right_touch))
  assert_eq(r.intersection(right_touch), empty)
  let bottom_touch = @math.Rect::new(10.0, 60.0, 30.0, 10.0)
  assert_false(r.intersects(bottom_touch))
  assert_eq(r.intersection(bottom_touch), empty)

  // Genuine overlap
  let overlap = @math.Rect::new(25.0, 50.0, 50.0, 50.0)
  assert_true(r.intersects(overlap))
  assert_eq(r.intersection(overlap), @math.Rect::new(25.0, 50.0, 15.0, 10.0))
  assert_false(r.intersects(empty))
  assert_eq(r.intersection(empty), empty)

  // contains_rect
  assert_true(r.contains_rect(r))
  assert_true(r.contains_rect(@math.Rect::new(12.0, 25.0, 10.0, 10.0)))
  assert_false(r.contains_rect(overlap))
  assert_false(r.contains_rect(empty))
  assert_false(empty.contains_rect(r))
  assert_false(empty.contains_rect(empty))
}

///|
test "Rect accessors, translate, inflate, outset, and inset" {
  let empty = @math.Rect::empty()
  let r = @math.Rect::from_origin_size(
    @math.Vec2::new(10.0, 20.0),
    @math.Size::new(100.0, 50.0),
  )
  assert_eq(r.min_x(), 10.0)
  assert_eq(r.min_y(), 20.0)
  assert_eq(r.max_x(), 110.0)
  assert_eq(r.max_y(), 70.0)
  assert_eq(r.origin(), @math.Vec2::new(10.0, 20.0))
  assert_eq(r.size(), @math.Size::new(100.0, 50.0))
  assert_eq(r.center(), @math.Vec2::new(60.0, 45.0))
  assert_eq(r.area(), 5000.0)
  assert_eq(r.perimeter(), 300.0)
  assert_eq(
    @math.Rect::from_points(@math.Vec2::new(110.0, 70.0), @math.Vec2::new(10.0, 20.0)),
    r,
  )

  assert_eq(r.translate(@math.Vec2::new(-5.0, 15.0)), @math.Rect::new(5.0, 35.0, 100.0, 50.0))
  assert_eq(r.translate_xy(2.0, -3.0), @math.Rect::new(12.0, 17.0, 100.0, 50.0))
  assert_eq(r.inflate(5.0, 10.0), @math.Rect::new(5.0, 10.0, 110.0, 70.0))
  assert_eq(r.inflate(-60.0, 0.0), empty)

  let edges = @math.Edges::new(2.0, 4.0, 6.0, 8.0)
  assert_eq(r.outset(edges), @math.Rect::from_ltrb(2.0, 18.0, 114.0, 76.0))
  assert_eq(r.inset(edges), @math.Rect::from_ltrb(18.0, 22.0, 106.0, 64.0))
  assert_eq(r.inset(@math.Edges::all(30.0)), empty)

  // Empty rect stays empty under every transform
  assert_eq(empty.translate(@math.Vec2::new(10.0, 10.0)), empty)
  assert_eq(empty.translate_xy(10.0, 10.0), empty)
  assert_eq(empty.inflate(10.0, 10.0), empty)
  assert_eq(empty.outset(edges), empty)
  assert_eq(empty.inset(edges), empty)
}

///|
test "Rect snap_to_pixel_grid closes adjacent half-pixel siblings with zero cracks across DPI scales" {
  let empty = @math.Rect::empty()
  let a = @math.Rect::new(0.0, 0.0, 50.5, 20.5)
  let b = @math.Rect::new(50.5, 0.0, 50.5, 20.5)
  let c = @math.Rect::new(101.0, 0.0, 50.5, 20.5)
  let below_a = @math.Rect::new(0.0, 20.5, 50.5, 20.5)

  // Guard cases: empty stays empty, non-positive/non-finite scale returns self
  assert_eq(empty.snap_to_pixel_grid(2.0), empty)
  assert_eq(a.snap_to_pixel_grid(0.0), a)
  assert_eq(a.snap_to_pixel_grid(-2.0), a)
  assert_eq(a.snap_to_pixel_grid(@double.not_a_number), a)
  assert_eq(a.snap_to_pixel_grid(@double.infinity), a)

  // 1x: 0..50.5 -> 0..51, 50.5..101 -> 51..101, 101..151.5 -> 101..152
  let a1 = a.snap_to_pixel_grid(1.0)
  let b1 = b.snap_to_pixel_grid(1.0)
  let c1 = c.snap_to_pixel_grid(1.0)
  let ba1 = below_a.snap_to_pixel_grid(1.0)
  assert_eq(a1, @math.Rect::new(0.0, 0.0, 51.0, 21.0))
  assert_eq(b1, @math.Rect::new(51.0, 0.0, 50.0, 21.0))
  assert_eq(c1, @math.Rect::new(101.0, 0.0, 51.0, 21.0))
  assert_eq(ba1, @math.Rect::new(0.0, 21.0, 51.0, 20.0))
  assert_eq(a1.max_x(), b1.min_x())
  assert_eq(b1.max_x(), c1.min_x())
  assert_eq(a1.max_y(), ba1.min_y())
  assert_false(a1.intersects(b1))
  assert_false(b1.intersects(c1))
  assert_false(a1.intersects(ba1))
  assert_eq(a1.width() + b1.width() + c1.width(), 152.0)

  // 2x: exact half-pixel alignment
  let a2 = a.snap_to_pixel_grid(2.0)
  let b2 = b.snap_to_pixel_grid(2.0)
  let c2 = c.snap_to_pixel_grid(2.0)
  let ba2 = below_a.snap_to_pixel_grid(2.0)
  assert_eq(a2, @math.Rect::new(0.0, 0.0, 50.5, 20.5))
  assert_eq(b2, @math.Rect::new(50.5, 0.0, 50.5, 20.5))
  assert_eq(c2, @math.Rect::new(101.0, 0.0, 50.5, 20.5))
  assert_eq(a2.max_x(), b2.min_x())
  assert_eq(b2.max_x(), c2.min_x())
  assert_eq(a2.max_y(), ba2.min_y())
  assert_false(a2.intersects(b2))

  // 1.5x fractional DPI scale: shared physical pixel edge is identical with zero crack
  let a15 = a.snap_to_pixel_grid(1.5)
  let b15 = b.snap_to_pixel_grid(1.5)
  let c15 = c.snap_to_pixel_grid(1.5)
  assert_true((a15.max_x() - b15.min_x()).abs() <= 1.0e-12)
  assert_true((b15.max_x() - c15.min_x()).abs() <= 1.0e-12)
  assert_eq((a15.max_x() * 1.5).round(), (b15.min_x() * 1.5).round())
  assert_eq((b15.max_x() * 1.5).round(), (c15.min_x() * 1.5).round())
  assert_false(a15.intersects(b15))
  assert_false(b15.intersects(c15))

  // Negative half-values (including [-0.5, 0) where Double::round can yield -0.0)
  let neg_a = @math.Rect::new(-10.5, -0.4, 10.1, 10.4)
  let neg_b = @math.Rect::new(-0.4, -0.4, 10.9, 10.4)
  let sna = neg_a.snap_to_pixel_grid(1.0)
  let snb = neg_b.snap_to_pixel_grid(1.0)
  assert_eq(sna.max_x(), snb.min_x())
  assert_eq(snb.x().reinterpret_as_int64(), 0L)
  assert_eq(snb.y().reinterpret_as_int64(), 0L)
  assert_false(sna.intersects(snb))

  // Tiny subpixel rect whose edges snap to the same physical pixel collapses to empty
  let sub = @math.Rect::new(10.1, 10.1, 0.2, 0.2)
  assert_eq(sub.snap_to_pixel_grid(1.0), empty)

  // Huge scale factor that overflows edge * scale_factor falls back to self safely
  let far = @math.Rect::new(1.0e300, 0.0, 100.0, 100.0)
  assert_eq(far.snap_to_pixel_grid(1.0e20), far)
}
