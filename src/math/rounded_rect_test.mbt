///|
fn rrect_approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
test "CornerRadii constructors, single-axis sharp canonicalization, sanitization, and scale" {
  let zero = @math.CornerRadii::zero()
  assert_true(zero.is_zero())
  assert_eq(zero.top_left(), @math.Vec2::zero())
  assert_eq(zero.top_right(), @math.Vec2::zero())
  assert_eq(zero.bottom_right(), @math.Vec2::zero())
  assert_eq(zero.bottom_left(), @math.Vec2::zero())

  let u = @math.CornerRadii::uniform(12.0)
  assert_false(u.is_zero())
  assert_eq(u.top_left(), @math.Vec2::new(12.0, 12.0))
  assert_eq(u.bottom_right(), @math.Vec2::new(12.0, 12.0))

  // Negative, zero, NaN, and Infinity canonicalize cleanly to sharp (0, 0)
  let nan = @double.not_a_number
  let inf = @double.infinity
  let ninf = @double.neg_infinity
  let sanitized = @math.CornerRadii::from_corners(-5.0, nan, inf, ninf)
  assert_eq(sanitized, zero)
  assert_eq(@math.CornerRadii::uniform(-0.0), zero)
  assert_eq(@math.CornerRadii::uniform(nan), zero)

  // Single axis <= 0 on an elliptical corner canonicalizes that corner to sharp (0, 0)
  let ell = @math.CornerRadii::from_elliptical(
    @math.Vec2::new(10.0, 0.0),
    @math.Vec2::new(0.0, 10.0),
    @math.Vec2::new(-3.0, 8.0),
    @math.Vec2::new(12.0, 6.0),
  )
  assert_eq(ell.top_left(), @math.Vec2::zero())
  assert_eq(ell.top_right(), @math.Vec2::zero())
  assert_eq(ell.bottom_right(), @math.Vec2::zero())
  assert_eq(ell.bottom_left(), @math.Vec2::new(12.0, 6.0))
  assert_false(ell.is_zero())

  // Scale positive, zero, negative, non-finite
  assert_eq(ell.scale(0.5).bottom_left(), @math.Vec2::new(6.0, 3.0))
  assert_eq(ell.scale(0.0), zero)
  assert_eq(ell.scale(-2.0), zero)
  assert_eq(ell.scale(nan), zero)
  assert_eq(ell.scale(inf), zero)

  // Eq & Hash reflexivity (can be used as Map key)
  let map : Map[@math.CornerRadii, Int32] = Map([])
  map[ell] = 42
  assert_eq(map.get(ell), Some(42))
}

///|
test "RoundedRect empty canonicalization and CSS Backgrounds-3 effective_radii clamping" {
  let empty = @math.RoundedRect::empty()
  assert_true(empty.is_empty())
  assert_true(empty.is_rect())
  assert_eq(empty.rect(), @math.Rect::empty())
  assert_eq(empty.radii(), @math.CornerRadii::zero())
  assert_eq(empty.effective_radii(), @math.CornerRadii::zero())
  assert_false(empty.contains_point(@math.Vec2::zero()))

  // Empty rect with non-zero radii canonicalizes cleanly to empty
  let from_empty = @math.RoundedRect::new(
    @math.Rect::new(10.0, 20.0, 0.0, 50.0),
    @math.CornerRadii::uniform(16.0),
  )
  assert_eq(from_empty, empty)
  assert_true(from_empty.is_empty())
  assert_eq(from_empty.effective_radii(), @math.CornerRadii::zero())

  // Unclamped radii stay exact
  let normal = @math.RoundedRect::new(
    @math.Rect::new(0.0, 0.0, 100.0, 80.0),
    @math.CornerRadii::from_corners(10.0, 20.0, 30.0, 15.0),
  )
  assert_false(normal.is_empty())
  assert_false(normal.is_rect())
  assert_eq(normal.effective_radii(), normal.radii())

  // Sharp RoundedRect via from_rect
  let sharp = @math.RoundedRect::from_rect(
    @math.Rect::new(0.0, 0.0, 40.0, 20.0),
  )
  assert_true(sharp.is_rect())
  assert_false(sharp.is_empty())

  // CSS Backgrounds-3 §5.5 proportional clamping:
  // width = 100, height = 50
  // top_sum = 80 + 40 = 120 -> ratio = 100/120 = 5/6 (minimum!)
  // bottom_sum = 12 + 12 = 24 -> ratio = 100/24
  // left_sum = 12 + 12 = 24 -> ratio = 50/24
  // right_sum = 18 + 12 = 30 -> ratio = 50/30
  // All 8 components (including non-overflowing bottom corners) scale by f = 5/6
  let over_top = @math.RoundedRect::new(
    @math.Rect::new(0.0, 0.0, 100.0, 50.0),
    @math.CornerRadii::from_elliptical(
      @math.Vec2::new(80.0, 12.0),
      @math.Vec2::new(40.0, 18.0),
      @math.Vec2::new(12.0, 12.0),
      @math.Vec2::new(12.0, 12.0),
    ),
  )
  let eff = over_top.effective_radii()
  let f = 100.0 / 120.0
  assert_true(rrect_approx_eq(eff.top_left().x(), 80.0 * f, 1.0e-12))
  assert_true(rrect_approx_eq(eff.top_left().y(), 12.0 * f, 1.0e-12))
  assert_true(rrect_approx_eq(eff.top_right().x(), 40.0 * f, 1.0e-12))
  assert_true(rrect_approx_eq(eff.top_right().y(), 18.0 * f, 1.0e-12))
  assert_true(rrect_approx_eq(eff.bottom_right().x(), 12.0 * f, 1.0e-12))
  assert_true(rrect_approx_eq(eff.bottom_right().y(), 12.0 * f, 1.0e-12))
  assert_true(rrect_approx_eq(eff.bottom_left().x(), 12.0 * f, 1.0e-12))
  assert_true(rrect_approx_eq(eff.bottom_left().y(), 12.0 * f, 1.0e-12))
  assert_true(eff.top_left().x() + eff.top_right().x() <= 100.0 + 1.0e-12)

  // Uniform oversized pill: 100x40 with r=60 -> height limits f = 40/120 = 1/3 -> all corners 20
  let pill = @math.RoundedRect::uniform(
    @math.Rect::new(0.0, 0.0, 100.0, 40.0),
    60.0,
  )
  let peff = pill.effective_radii()
  assert_true(rrect_approx_eq(peff.top_left().x(), 20.0, 1.0e-12))
  assert_true(rrect_approx_eq(peff.top_left().y(), 20.0, 1.0e-12))
  assert_true(rrect_approx_eq(peff.bottom_right().x(), 20.0, 1.0e-12))

  // Huge 1e308 radii do not overflow sum to NaN/0
  let huge = @math.RoundedRect::new(
    @math.Rect::new(0.0, 0.0, 100.0, 100.0),
    @math.CornerRadii::uniform(1.0e308),
  )
  let heff = huge.effective_radii()
  assert_true(rrect_approx_eq(heff.top_left().x(), 50.0, 1.0e-9))
  assert_true(rrect_approx_eq(heff.top_left().y(), 50.0, 1.0e-9))
}

///|
test "RoundedRect quarter-ellipse contains_point precision on all four corners and half-open edges" {
  // Non-origin rect [10, 110) x [20, 80) (100x60) with distinct elliptical corners
  let rr = @math.RoundedRect::new(
    @math.Rect::new(10.0, 20.0, 100.0, 60.0),
    @math.CornerRadii::from_elliptical(
      @math.Vec2::new(20.0, 10.0), // TL: rx=20, ry=10
      @math.Vec2::new(30.0, 20.0), // TR: rx=30, ry=20
      @math.Vec2::new(15.0, 25.0), // BR: rx=15, ry=25
      @math.Vec2::zero(), // BL: sharp corner
    ),
  )

  // Center and non-corner interior accepted
  assert_true(rr.contains_point(@math.Vec2::new(60.0, 50.0)))
  // Half-open outer boundary: left/top tangents accepted, right/bottom edges rejected
  assert_true(rr.contains_point(@math.Vec2::new(30.0, 20.0))) // top tangent of TL
  assert_true(rr.contains_point(@math.Vec2::new(10.0, 30.0))) // left tangent of TL
  assert_true(rr.contains_point(@math.Vec2::new(10.0, 79.9999))) // sharp BL inside
  assert_false(rr.contains_point(@math.Vec2::new(110.0, 50.0))) // right edge (half-open)
  assert_false(rr.contains_point(@math.Vec2::new(60.0, 80.0))) // bottom edge (half-open)

  // Outer bounding box corners outside the quarter-ellipses are rejected
  assert_false(rr.contains_point(@math.Vec2::new(10.0, 20.0))) // TL corner
  assert_false(rr.contains_point(@math.Vec2::new(109.999, 20.0))) // TR corner
  assert_false(rr.contains_point(@math.Vec2::new(109.999, 79.999))) // BR corner
  // Sharp BL corner vertex inside half-open bounds is accepted
  assert_true(rr.contains_point(@math.Vec2::new(10.0001, 79.9999)))

  // Quarter-ellipse arc +/- 1e-4 precision checks at 45 degrees (cos=sin=sqrt(0.5))
  let s = 0.5.sqrt()
  let eps = 1.0e-4

  // TL center = (30, 30), rx = 20, ry = 10; boundary at (30 - 20*s, 30 - 10*s)
  let tl_in = @math.Vec2::new(30.0 - 20.0 * s + eps, 30.0 - 10.0 * s + eps)
  let tl_out = @math.Vec2::new(30.0 - 20.0 * s - eps, 30.0 - 10.0 * s - eps)
  assert_true(rr.contains_point(tl_in))
  assert_false(rr.contains_point(tl_out))

  // TR center = (80, 40), rx = 30, ry = 20; boundary at (80 + 30*s, 40 - 20*s)
  let tr_in = @math.Vec2::new(80.0 + 30.0 * s - eps, 40.0 - 20.0 * s + eps)
  let tr_out = @math.Vec2::new(80.0 + 30.0 * s + eps, 40.0 - 20.0 * s - eps)
  assert_true(rr.contains_point(tr_in))
  assert_false(rr.contains_point(tr_out))

  // BR center = (95, 55), rx = 15, ry = 25; boundary at (95 + 15*s, 55 + 25*s)
  let br_in = @math.Vec2::new(95.0 + 15.0 * s - eps, 55.0 + 25.0 * s - eps)
  let br_out = @math.Vec2::new(95.0 + 15.0 * s + eps, 55.0 + 25.0 * s + eps)
  assert_true(rr.contains_point(br_in))
  assert_false(rr.contains_point(br_out))

  // Oversized radii use effective_radii() for hit-testing (circle of radius 20 in 40x40 box)
  let circle = @math.RoundedRect::uniform(
    @math.Rect::new(0.0, 0.0, 40.0, 40.0),
    100.0,
  )
  // BL corner of circle: center = (20, 20), r = 20; boundary at (20 - 20*s, 20 + 20*s)
  assert_true(
    circle.contains_point(
      @math.Vec2::new(20.0 - 20.0 * s + eps, 20.0 + 20.0 * s - eps),
    ),
  )
  assert_false(
    circle.contains_point(
      @math.Vec2::new(20.0 - 20.0 * s - eps, 20.0 + 20.0 * s + eps),
    ),
  )

  // Negative-coordinate rounded rect with 30-degree elliptical arc test (cos30=sqrt(3)/2, sin30=0.5)
  let neg_rr = @math.RoundedRect::new(
    @math.Rect::new(-200.0, -150.0, 100.0, 60.0),
    @math.CornerRadii::from_elliptical(
      @math.Vec2::new(24.0, 12.0),
      @math.Vec2::new(24.0, 12.0),
      @math.Vec2::new(24.0, 12.0),
      @math.Vec2::new(24.0, 12.0),
    ),
  )
  let c30 = 3.0.sqrt() * 0.5
  let s30 = 0.5
  // TL center = (-176, -138), boundary at (-176 - 24*c30, -138 - 12*s30)
  assert_true(
    neg_rr.contains_point(
      @math.Vec2::new(-176.0 - 24.0 * c30 + eps, -138.0 - 12.0 * s30 + eps),
    ),
  )
  assert_false(
    neg_rr.contains_point(
      @math.Vec2::new(-176.0 - 24.0 * c30 - eps, -138.0 - 12.0 * s30 - eps),
    ),
  )
  // Full-pill vertical seam x == l + tl.x == r - tr.x inside top arc
  let pill = @math.RoundedRect::uniform(
    @math.Rect::new(0.0, 0.0, 40.0, 40.0),
    20.0,
  )
  assert_true(pill.contains_point(@math.Vec2::new(20.0, 0.0)))
  assert_true(pill.contains_point(@math.Vec2::new(0.0, 20.0)))
  assert_false(pill.contains_point(@math.Vec2::new(40.0, 20.0)))
  assert_false(pill.contains_point(@math.Vec2::new(20.0, 40.0)))
}

///|
test "RoundedRect concentric outset, inset, inflate, and translate" {
  let empty = @math.RoundedRect::empty()
  let edges = @math.Edges::new(4.0, 6.0, 8.0, 2.0)

  // Empty stays empty under all operations
  assert_eq(empty.outset(edges), empty)
  assert_eq(empty.inset(edges), empty)
  assert_eq(empty.inflate(5.0, 5.0), empty)
  assert_eq(empty.translate(@math.Vec2::new(10.0, 20.0)), empty)

  // Mix of rounded and sharp corners
  let base = @math.RoundedRect::new(
    @math.Rect::new(10.0, 20.0, 100.0, 80.0),
    @math.CornerRadii::from_corners(10.0, 0.0, 6.0, 12.0),
  )

  // Outset: non-zero corners expand asymmetrically; sharp TR stays sharp (0, 0)
  let out = base.outset(edges)
  assert_eq(out.rect(), @math.Rect::from_ltrb(8.0, 16.0, 116.0, 108.0))
  assert_eq(out.radii().top_left(), @math.Vec2::new(12.0, 14.0)) // +left(2), +top(4)
  assert_eq(out.radii().top_right(), @math.Vec2::zero()) // sharp stays sharp!
  assert_eq(out.radii().bottom_right(), @math.Vec2::new(12.0, 14.0)) // +right(6), +bottom(8)
  assert_eq(out.radii().bottom_left(), @math.Vec2::new(14.0, 20.0)) // +left(2), +bottom(8)

  // Outset with negative edges shrinks radii clamped at 0 (sharp)
  let neg_out = base.outset(@math.Edges::all(-8.0))
  assert_eq(neg_out.rect(), @math.Rect::new(18.0, 28.0, 84.0, 64.0))
  assert_eq(neg_out.radii().top_left(), @math.Vec2::new(2.0, 2.0))
  assert_eq(neg_out.radii().top_right(), @math.Vec2::zero())
  assert_eq(neg_out.radii().bottom_right(), @math.Vec2::zero()) // 6 - 8 -> 0
  assert_eq(neg_out.radii().bottom_left(), @math.Vec2::new(4.0, 4.0))

  // Inset: non-zero corners shrink and clamp to sharp when either axis <= 0
  let ins = base.inset(edges)
  assert_eq(ins.rect(), @math.Rect::from_ltrb(12.0, 24.0, 104.0, 92.0))
  assert_eq(ins.radii().top_left(), @math.Vec2::new(8.0, 6.0)) // 10-2, 10-4
  assert_eq(ins.radii().top_right(), @math.Vec2::zero())
  assert_eq(ins.radii().bottom_right(), @math.Vec2::zero()) // 6-6=0 -> sharp
  assert_eq(ins.radii().bottom_left(), @math.Vec2::new(10.0, 4.0)) // 12-2, 12-8

  // Inset collapsing rect returns empty
  assert_eq(base.inset(@math.Edges::all(50.0)), empty)

  // Oversized raw radii use effective_radii() as outset/inset baseline
  let over = @math.RoundedRect::uniform(
    @math.Rect::new(0.0, 0.0, 40.0, 40.0),
    100.0,
  )
  // effective radius is 20 -> outset by 5 yields 25 (not 105!), inset by 5 yields 15 (not 95!)
  let over_out = over.outset(@math.Edges::all(5.0))
  assert_eq(over_out.rect(), @math.Rect::new(-5.0, -5.0, 50.0, 50.0))
  assert_eq(over_out.radii().top_left(), @math.Vec2::new(25.0, 25.0))
  let over_in = over.inset(@math.Edges::all(5.0))
  assert_eq(over_in.rect(), @math.Rect::new(5.0, 5.0, 30.0, 30.0))
  assert_eq(over_in.radii().top_left(), @math.Vec2::new(15.0, 15.0))

  // Translate preserves radii
  let moved = base.translate(@math.Vec2::new(-10.0, 5.0))
  assert_eq(moved.rect(), @math.Rect::new(0.0, 25.0, 100.0, 80.0))
  assert_eq(moved.radii(), base.radii())
}
