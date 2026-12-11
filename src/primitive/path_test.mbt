///|
fn approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
fn add_circle_ccw(
  b : @primitive.VectorPathBuilder,
  center : @math.Vec2,
  radius : Double,
) -> Unit {
  let k = radius * 0.5522847498307936
  let cx = center.x()
  let cy = center.y()
  b.move_to(@math.Vec2::new(cx + radius, cy))
  b.cubic_to(
    @math.Vec2::new(cx + radius, cy - k),
    @math.Vec2::new(cx + k, cy - radius),
    @math.Vec2::new(cx, cy - radius),
  )
  b.cubic_to(
    @math.Vec2::new(cx - k, cy - radius),
    @math.Vec2::new(cx - radius, cy - k),
    @math.Vec2::new(cx - radius, cy),
  )
  b.cubic_to(
    @math.Vec2::new(cx - radius, cy + k),
    @math.Vec2::new(cx - k, cy + radius),
    @math.Vec2::new(cx, cy + radius),
  )
  b.cubic_to(
    @math.Vec2::new(cx + k, cy + radius),
    @math.Vec2::new(cx + radius, cy + k),
    @math.Vec2::new(cx + radius, cy),
  )
  b.close()
}

///|
fn make_five_point_star(
  cx : Double,
  cy : Double,
  radius : Double,
  fill_rule : @primitive.FillRule,
) -> @primitive.VectorPath {
  let b = @primitive.VectorPathBuilder::new(fill_rule~)
  let pi = 3.141592653589793
  let order : Array[Int32] = [0, 2, 4, 1, 3]
  for i = 0; i < order.length(); i = i + 1 {
    let idx = order[i].to_double()
    let angle = -pi * 0.5 + idx * (2.0 * pi / 5.0)
    let pt = @math.Vec2::new(
      cx + radius * @core_math.cos(angle),
      cy + radius * @core_math.sin(angle),
    )
    if i == 0 {
      b.move_to(pt)
    } else {
      b.line_to(pt)
    }
  }
  b.close()
  b.build()
}

///|
test "VectorPath defensive copying, builder isolation, and has_closed_subpath" {
  let cmds : Array[@primitive.PathCommand] = [
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(10.0, 0.0)),
  ]
  let p = @primitive.VectorPath::new(cmds)
  cmds.push(@primitive.PathCommand::Close)
  assert_eq(p.command_count(), 2)
  assert_false(p.has_closed_subpath())

  let exported = p.commands()
  exported.clear()
  assert_eq(p.command_count(), 2)

  // Builder mutation after build() does not mutate previously built path
  let b = @primitive.VectorPathBuilder::new()
  b.move_to(@math.Vec2::new(0.0, 0.0))
  b.line_to(@math.Vec2::new(20.0, 0.0))
  let open_p = b.build()
  b.line_to(@math.Vec2::new(20.0, 20.0))
  b.close()
  let closed_p = b.build()
  assert_eq(open_p.command_count(), 2)
  assert_false(open_p.has_closed_subpath())
  assert_eq(closed_p.command_count(), 4)
  assert_true(closed_p.has_closed_subpath())

  // Stray leading Close does not count as a closed subpath
  let stray_close = @primitive.VectorPath::new([@primitive.PathCommand::Close])
  assert_false(stray_close.has_closed_subpath())
  assert_eq(stray_close.bounds(), @math.Rect::empty())
}

///|
test "VectorPath analytic quadratic and cubic Bezier tight bounds" {
  // 1. Quadratic arch: control point at y=100, exact curve peak at t=0.5 is y=50
  let qb = @primitive.VectorPathBuilder::new()
  qb.move_to(@math.Vec2::new(0.0, 0.0))
  qb.quad_to(@math.Vec2::new(50.0, 100.0), @math.Vec2::new(100.0, 0.0))
  let q_bounds = qb.build().bounds()
  assert_true(approx_eq(q_bounds.min_x(), 0.0, 1.0e-12))
  assert_true(approx_eq(q_bounds.min_y(), 0.0, 1.0e-12))
  assert_true(approx_eq(q_bounds.max_x(), 100.0, 1.0e-12))
  assert_true(approx_eq(q_bounds.max_y(), 50.0, 1.0e-12))
  // Strictly tighter than convex control hull (max_y = 100)
  assert_true(q_bounds.max_y() < 100.0)

  // 2. Cubic arch (0,0)-(0,100)-(100,100)-(100,0): exact peak y=75 at t=0.5
  let cb = @primitive.VectorPathBuilder::new()
  cb.move_to(@math.Vec2::new(0.0, 0.0))
  cb.cubic_to(
    @math.Vec2::new(0.0, 100.0),
    @math.Vec2::new(100.0, 100.0),
    @math.Vec2::new(100.0, 0.0),
  )
  let c_bounds = cb.build().bounds()
  assert_true(approx_eq(c_bounds.min_x(), 0.0, 1.0e-12))
  assert_true(approx_eq(c_bounds.min_y(), 0.0, 1.0e-12))
  assert_true(approx_eq(c_bounds.max_x(), 100.0, 1.0e-12))
  assert_true(approx_eq(c_bounds.max_y(), 75.0, 1.0e-12))
  assert_true(c_bounds.max_y() < 100.0)

  // 3. Cubic S-curve (0,0)-(33,100)-(66,-100)-(100,0): exact extrema +/- 100*sqrt(3)/6
  let sb = @primitive.VectorPathBuilder::new()
  sb.move_to(@math.Vec2::new(0.0, 0.0))
  sb.cubic_to(
    @math.Vec2::new(33.0, 100.0),
    @math.Vec2::new(66.0, -100.0),
    @math.Vec2::new(100.0, 0.0),
  )
  let s_bounds = sb.build().bounds()
  let expected_ext = 100.0 * 3.0.sqrt() / 6.0
  assert_true(approx_eq(s_bounds.min_y(), -expected_ext, 1.0e-9))
  assert_true(approx_eq(s_bounds.max_y(), expected_ext, 1.0e-9))
  assert_true(s_bounds.max_y() < 30.0)

  // 4. Linear-degenerate cubic (a == 0): y = (0, 60, 60, 0) -> peak y = 45 at t = 0.5
  let db = @primitive.VectorPathBuilder::new()
  db.move_to(@math.Vec2::new(0.0, 0.0))
  db.cubic_to(
    @math.Vec2::new(10.0, 60.0),
    @math.Vec2::new(20.0, 60.0),
    @math.Vec2::new(30.0, 0.0),
  )
  let d_bounds = db.build().bounds()
  assert_true(approx_eq(d_bounds.max_y(), 45.0, 1.0e-12))

  // 5. Degenerate paths (empty, isolated MoveTo, 1D horizontal/vertical) -> Rect::empty()
  assert_eq(@primitive.VectorPath::empty().bounds(), @math.Rect::empty())
  let only_move = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(10.0, 20.0)),
  ])
  assert_eq(only_move.bounds(), @math.Rect::empty())
  let h_line = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 15.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 15.0)),
  ])
  assert_eq(h_line.bounds(), @math.Rect::empty())
  let v_line = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(15.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(15.0, 100.0)),
  ])
  assert_eq(v_line.bounds(), @math.Rect::empty())
}

///|
test "R-03 adaptive De Casteljau at 1e7 px, coincident points, closed loops, and depth guard" {
  let offset = 1.0e7
  // 1. 1e7 px shifted cubic arch: tight bounds and bounded subdivision
  let b_big = @primitive.VectorPathBuilder::new()
  b_big.move_to(@math.Vec2::new(offset, offset))
  b_big.cubic_to(
    @math.Vec2::new(offset, offset + 100.0),
    @math.Vec2::new(offset + 100.0, offset + 100.0),
    @math.Vec2::new(offset + 100.0, offset),
  )
  let p_big = b_big.build()
  let big_bounds = p_big.bounds()
  assert_true(approx_eq(big_bounds.width(), 100.0, 1.0e-6))
  assert_true(approx_eq(big_bounds.height(), 75.0, 1.0e-6))

  let flat_big = p_big.flatten(tolerance=0.25)
  assert_eq(flat_big.length(), 1)
  let big_pts = flat_big[0].points()
  // Should subdivide smoothly without hitting worst-case 2^16 saturation
  assert_true(big_pts.length() >= 5 && big_pts.length() <= 128)
  for i = 0; i < big_pts.length(); i = i + 1 {
    assert_true(big_pts[i].is_finite())
  }

  // 2. Coincident control points (p0 == p1 == p2 == p3) terminate immediately
  let pt0 = @math.Vec2::new(42.0, 42.0)
  let p_coinc = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(pt0),
    @primitive.PathCommand::CubicTo(pt0, pt0, pt0),
    @primitive.PathCommand::QuadTo(pt0, pt0),
  ])
  let flat_coinc = p_coinc.flatten()
  assert_eq(flat_coinc.length(), 1)
  assert_eq(flat_coinc[0].point_count(), 3)

  // 3. Closed loop cubic (p0 == p3) must still subdivide (does not divide by zero chord)
  let p_loop = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::CubicTo(
      @math.Vec2::new(100.0, 100.0),
      @math.Vec2::new(-100.0, 100.0),
      @math.Vec2::new(0.0, 0.0),
    ),
  ])
  let flat_loop = p_loop.flatten(tolerance=0.25)
  assert_eq(flat_loop.length(), 1)
  assert_true(flat_loop[0].point_count() > 8)
  // Exact peak of (0,0)-(100,100)-(-100,100)-(0,0) is y = 75 at t=0.5
  let loop_bounds = p_loop.bounds()
  assert_true(approx_eq(loop_bounds.max_y(), 75.0, 1.0e-12))
  assert_true(p_loop.contains_fill(@math.Vec2::new(0.0, 40.0)))
  assert_false(p_loop.contains_fill(@math.Vec2::new(0.0, 80.0)))

  // 4. Straight cubic does not wastefully subdivide
  let p_straight = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::CubicTo(
      @math.Vec2::new(33.333333333333336, 0.0),
      @math.Vec2::new(66.66666666666667, 0.0),
      @math.Vec2::new(100.0, 0.0),
    ),
  ])
  assert_eq(p_straight.flatten()[0].point_count(), 2)

  // 5. Non-finite / negative / ultra-tiny tolerance safely clamped and terminates
  let flat_nan = p_big.flatten(tolerance=@double.not_a_number)
  assert_eq(flat_nan.length(), 1)
  assert_true(flat_nan[0].point_count() >= 5)
  let flat_tiny = p_big.flatten(tolerance=1.0e-15)
  assert_eq(flat_tiny.length(), 1)
  assert_true(flat_tiny[0].point_count() <= 65537)
}

///|
test "contains_fill distinguishes NonZero vs EvenOdd on star, rings, concave, and curves" {
  // 1. Self-intersecting 5-pointed star
  let star_nz = make_five_point_star(0.0, 0.0, 100.0, @primitive.FillRule::NonZero)
  let star_eo = make_five_point_star(0.0, 0.0, 100.0, @primitive.FillRule::EvenOdd)

  // Center pentagon has winding +/-2
  assert_true(star_nz.contains_fill(@math.Vec2::new(0.0, 0.0)))
  assert_false(star_eo.contains_fill(@math.Vec2::new(0.0, 0.0)))
  // Top star tip (near (0, -80)) has winding +/-1
  assert_true(star_nz.contains_fill(@math.Vec2::new(0.0, -80.0)))
  assert_true(star_eo.contains_fill(@math.Vec2::new(0.0, -80.0)))
  // Exterior notch between top and upper-right tips
  assert_false(star_nz.contains_fill(@math.Vec2::new(50.0, -60.0)))
  assert_false(star_eo.contains_fill(@math.Vec2::new(50.0, -60.0)))

  // 2. Concentric hollow ring with OPPOSITE winding (outer CW, inner CCW)
  let b_opp = @primitive.VectorPathBuilder::new(fill_rule=@primitive.FillRule::NonZero)
  b_opp.add_circle(@math.Vec2::zero(), 50.0)
  add_circle_ccw(b_opp, @math.Vec2::zero(), 25.0)
  let ring_opp_nz = b_opp.build()
  let ring_opp_eo = ring_opp_nz.with_fill_rule(@primitive.FillRule::EvenOdd)
  // Center hole has winding 0 -> false under both rules
  assert_false(ring_opp_nz.contains_fill(@math.Vec2::new(0.0, 0.0)))
  assert_false(ring_opp_eo.contains_fill(@math.Vec2::new(0.0, 0.0)))
  // Annulus at (37, 0) has winding +1 -> true under both rules
  assert_true(ring_opp_nz.contains_fill(@math.Vec2::new(37.0, 0.0)))
  assert_true(ring_opp_eo.contains_fill(@math.Vec2::new(37.0, 0.0)))
  // Outside at (60, 0) -> false under both
  assert_false(ring_opp_nz.contains_fill(@math.Vec2::new(60.0, 0.0)))
  assert_false(ring_opp_eo.contains_fill(@math.Vec2::new(60.0, 0.0)))

  // 3. Concentric ring with SAME winding (outer CW, inner CW)
  let b_same = @primitive.VectorPathBuilder::new(fill_rule=@primitive.FillRule::NonZero)
  b_same.add_circle(@math.Vec2::zero(), 50.0)
  b_same.add_circle(@math.Vec2::zero(), 25.0)
  let ring_same_nz = b_same.build()
  let ring_same_eo = ring_same_nz.with_fill_rule(@primitive.FillRule::EvenOdd)
  // Center has winding +2 -> NonZero true, EvenOdd false!
  assert_true(ring_same_nz.contains_fill(@math.Vec2::new(0.0, 0.0)))
  assert_false(ring_same_eo.contains_fill(@math.Vec2::new(0.0, 0.0)))
  assert_true(ring_same_nz.contains_fill(@math.Vec2::new(37.0, 0.0)))
  assert_true(ring_same_eo.contains_fill(@math.Vec2::new(37.0, 0.0)))

  // 4. Concave U-shape polygon (open subpath implicitly closed)
  let u = @primitive.VectorPathBuilder::new()
  u.move_to(@math.Vec2::new(0.0, 0.0))
  u.line_to(@math.Vec2::new(20.0, 0.0))
  u.line_to(@math.Vec2::new(20.0, 60.0))
  u.line_to(@math.Vec2::new(80.0, 60.0))
  u.line_to(@math.Vec2::new(80.0, 0.0))
  u.line_to(@math.Vec2::new(100.0, 0.0))
  u.line_to(@math.Vec2::new(100.0, 100.0))
  u.line_to(@math.Vec2::new(0.0, 100.0))
  let u_path = u.build()
  assert_true(u_path.contains_fill(@math.Vec2::new(10.0, 30.0)))
  assert_true(u_path.contains_fill(@math.Vec2::new(90.0, 30.0)))
  assert_true(u_path.contains_fill(@math.Vec2::new(50.0, 80.0)))
  assert_false(u_path.contains_fill(@math.Vec2::new(50.0, 30.0)))

  // 5. RoundedRect curve cutout
  let rr = @primitive.VectorPath::from_rounded_rect(
    @math.RoundedRect::uniform(@math.Rect::new(0.0, 0.0, 100.0, 100.0), 25.0),
  )
  assert_true(rr.contains_fill(@math.Vec2::new(50.0, 50.0)))
  assert_true(rr.contains_fill(@math.Vec2::new(15.0, 15.0)))
  assert_false(rr.contains_fill(@math.Vec2::new(2.0, 2.0)))
  assert_false(rr.contains_fill(@math.Vec2::new(98.0, 98.0)))
}

///|
test "R-03 contains_fill ray through exact vertices, horizontal edges, and 1e7 px" {
  // 1. Diamond: ray y=50 passes directly through left (0,50) and right (100,50) vertices
  let db = @primitive.VectorPathBuilder::new()
  db.move_to(@math.Vec2::new(50.0, 0.0))
  db.line_to(@math.Vec2::new(100.0, 50.0))
  db.line_to(@math.Vec2::new(50.0, 100.0))
  db.line_to(@math.Vec2::new(0.0, 50.0))
  db.close()
  let diamond = db.build()
  assert_true(diamond.contains_fill(@math.Vec2::new(50.0, 50.0)))
  assert_true(diamond.contains_fill(@math.Vec2::new(10.0, 50.0)))
  assert_false(diamond.contains_fill(@math.Vec2::new(-10.0, 50.0)))
  assert_false(diamond.contains_fill(@math.Vec2::new(110.0, 50.0)))

  // 2. Stepped polygon with horizontal edge & concave V-notch right at y=50
  let sb = @primitive.VectorPathBuilder::new()
  sb.move_to(@math.Vec2::new(0.0, 0.0))
  sb.line_to(@math.Vec2::new(100.0, 0.0))
  // Right side steps outward horizontally at y=50
  sb.line_to(@math.Vec2::new(100.0, 50.0))
  sb.line_to(@math.Vec2::new(140.0, 50.0))
  sb.line_to(@math.Vec2::new(140.0, 100.0))
  sb.line_to(@math.Vec2::new(0.0, 100.0))
  // Left side has a V-peak grazing y=50 inward to x=30
  sb.line_to(@math.Vec2::new(30.0, 50.0))
  sb.close()
  let stepped = sb.build()
  // Point to the left of the V-notch at y=50 is OUTSIDE
  assert_false(stepped.contains_fill(@math.Vec2::new(10.0, 50.0)))
  // Point strictly inside at y=50 (ray passes along the horizontal step edge (100,50)-(140,50))
  assert_true(stepped.contains_fill(@math.Vec2::new(50.0, 50.0)))
  // Point strictly outside to the right at y=50
  assert_false(stepped.contains_fill(@math.Vec2::new(150.0, 50.0)))

  // 3. Concave valley touching y=50 from above: ray from left must NOT flip parity
  let vb = @primitive.VectorPathBuilder::new()
  vb.move_to(@math.Vec2::new(0.0, 0.0))
  vb.line_to(@math.Vec2::new(100.0, 0.0))
  vb.line_to(@math.Vec2::new(100.0, 100.0))
  vb.line_to(@math.Vec2::new(70.0, 100.0))
  vb.line_to(@math.Vec2::new(50.0, 50.0)) // apex touches y=50 from below
  vb.line_to(@math.Vec2::new(30.0, 100.0))
  vb.line_to(@math.Vec2::new(0.0, 100.0))
  vb.close()
  let v_poly = vb.build()
  assert_true(v_poly.contains_fill(@math.Vec2::new(20.0, 50.0)))
  assert_true(v_poly.contains_fill(@math.Vec2::new(80.0, 50.0)))
  assert_false(v_poly.contains_fill(@math.Vec2::new(-5.0, 50.0)))

  // 4. 1e7 px shifted polygon fill containment
  let off = 1.0e7
  let big_rect = @primitive.VectorPath::from_rect(
    @math.Rect::new(off, off, 100.0, 100.0),
  )
  assert_true(big_rect.contains_fill(@math.Vec2::new(off + 50.0, off + 50.0)))
  assert_false(big_rect.contains_fill(@math.Vec2::new(off - 1.0, off + 50.0)))
  assert_false(big_rect.contains_fill(@math.Vec2::new(off + 101.0, off + 50.0)))
}

///|
test "contains_stroke covers Butt/Round/Square caps and degenerate closed dot" {
  let black = @math.Color::black()
  let line = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 0.0)),
  ])
  let s_butt = @primitive.StrokeStyle::solid(20.0, black, cap=@primitive.StrokeCap::Butt)
  let s_round = @primitive.StrokeStyle::solid(20.0, black, cap=@primitive.StrokeCap::Round)
  let s_square = @primitive.StrokeStyle::solid(20.0, black, cap=@primitive.StrokeCap::Square)

  // Body interior (r = 10)
  assert_true(line.contains_stroke(@math.Vec2::new(50.0, 9.0), s_butt))
  assert_false(line.contains_stroke(@math.Vec2::new(50.0, 11.0), s_butt))

  // End cap centerline at (105, 0): 5 px past endpoint
  assert_false(line.contains_stroke(@math.Vec2::new(105.0, 0.0), s_butt))
  assert_true(line.contains_stroke(@math.Vec2::new(105.0, 0.0), s_round))
  assert_true(line.contains_stroke(@math.Vec2::new(105.0, 0.0), s_square))

  // End cap corner at (108, 8): dist=sqrt(128) > 10, inside Square [100,110]x[-10,10]
  assert_false(line.contains_stroke(@math.Vec2::new(108.0, 8.0), s_butt))
  assert_false(line.contains_stroke(@math.Vec2::new(108.0, 8.0), s_round))
  assert_true(line.contains_stroke(@math.Vec2::new(108.0, 8.0), s_square))

  // Start cap at (-8, -8) and (-5, 0)
  assert_false(line.contains_stroke(@math.Vec2::new(-5.0, 0.0), s_butt))
  assert_true(line.contains_stroke(@math.Vec2::new(-5.0, 0.0), s_round))
  assert_true(line.contains_stroke(@math.Vec2::new(-8.0, -8.0), s_square))
  assert_false(line.contains_stroke(@math.Vec2::new(-8.0, -8.0), s_round))

  // Past cap extent at (111, 0)
  assert_false(line.contains_stroke(@math.Vec2::new(111.0, 0.0), s_square))
  assert_false(line.contains_stroke(@math.Vec2::new(111.0, 0.0), s_round))

  // Degenerate zero-length closed single-point subpath [MoveTo(50,50), Close]
  let dot_path = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(50.0, 50.0)),
    @primitive.PathCommand::Close,
  ])
  assert_false(dot_path.contains_stroke(@math.Vec2::new(50.0, 50.0), s_butt))
  assert_true(dot_path.contains_stroke(@math.Vec2::new(50.0, 50.0), s_round))
  assert_true(dot_path.contains_stroke(@math.Vec2::new(50.0, 50.0), s_square))
  assert_false(dot_path.contains_stroke(@math.Vec2::new(58.0, 58.0), s_round))
  assert_true(dot_path.contains_stroke(@math.Vec2::new(58.0, 58.0), s_square))

  // Invisible stroke always false
  let s_zero = @primitive.StrokeStyle::solid(0.0, black)
  assert_false(line.contains_stroke(@math.Vec2::new(50.0, 0.0), s_zero))
  let s_none = @primitive.StrokeStyle::new(20.0, @primitive.Paint::None)
  assert_false(line.contains_stroke(@math.Vec2::new(50.0, 0.0), s_none))
}

///|
test "R-03 contains_stroke covers Miter/Round/Bevel joins, miter fallback, and 180-deg foldback" {
  let black = @math.Color::black()
  // 1. 90-degree corner at (100, 0), width=20 (r=10), outer miter apex at (110, -10)
  let corner = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 100.0)),
  ])
  let s_bevel = @primitive.StrokeStyle::solid(20.0, black, join=@primitive.StrokeJoin::Bevel)
  let s_round = @primitive.StrokeStyle::solid(20.0, black, join=@primitive.StrokeJoin::Round)
  let s_miter = @primitive.StrokeStyle::solid(20.0, black, join=@primitive.StrokeJoin::Miter)

  // (103, -3): inside Bevel triangle, Round arc, and Miter quad
  assert_true(corner.contains_stroke(@math.Vec2::new(103.0, -3.0), s_bevel))
  assert_true(corner.contains_stroke(@math.Vec2::new(103.0, -3.0), s_round))
  assert_true(corner.contains_stroke(@math.Vec2::new(103.0, -3.0), s_miter))

  // (106, -6): outside Bevel (6+6=12 > 10), inside Round (sqrt(72)=8.485 < 10) and Miter
  assert_false(corner.contains_stroke(@math.Vec2::new(106.0, -6.0), s_bevel))
  assert_true(corner.contains_stroke(@math.Vec2::new(106.0, -6.0), s_round))
  assert_true(corner.contains_stroke(@math.Vec2::new(106.0, -6.0), s_miter))

  // (109, -9): outside Round (sqrt(162)=12.73 > 10), strictly inside Miter quad
  assert_false(corner.contains_stroke(@math.Vec2::new(109.0, -9.0), s_bevel))
  assert_false(corner.contains_stroke(@math.Vec2::new(109.0, -9.0), s_round))
  assert_true(corner.contains_stroke(@math.Vec2::new(109.0, -9.0), s_miter))

  // (111, -11): outside all joins
  assert_false(corner.contains_stroke(@math.Vec2::new(111.0, -11.0), s_miter))

  // 2. Sharp acute hairpin (1/sin(theta/2) ~= 10.148): miter fallback to Bevel
  let hairpin = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(0.0, 20.0)),
  ])
  let s_miter_low = @primitive.StrokeStyle::solid(
    20.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=4.0,
  )
  let s_miter_high = @primitive.StrokeStyle::solid(
    20.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=11.0,
  )
  // Point (150, -5) lies inside the sharp miter spike, far outside the bevel triangle
  assert_false(hairpin.contains_stroke(@math.Vec2::new(150.0, -5.0), s_miter_low))
  assert_true(hairpin.contains_stroke(@math.Vec2::new(150.0, -5.0), s_miter_high))

  // 3. Exact 180-degree foldback at (100, 0): Miter and Bevel do not protrude, Round does
  let foldback = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(0.0, 0.0)),
  ])
  let s_miter_huge = @primitive.StrokeStyle::solid(
    20.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=1000.0,
  )
  assert_true(foldback.contains_stroke(@math.Vec2::new(105.0, 0.0), s_round))
  assert_false(foldback.contains_stroke(@math.Vec2::new(105.0, 0.0), s_bevel))
  assert_false(foldback.contains_stroke(@math.Vec2::new(105.0, 0.0), s_miter_huge))
}

///|
test "contains_stroke alignment semantics (Center/Inside/Outside) and open fallback" {
  let black = @math.Color::black()
  let rect_path = @primitive.VectorPath::from_rect(
    @math.Rect::new(0.0, 0.0, 100.0, 100.0),
  )
  let s_center = @primitive.StrokeStyle::solid(
    10.0,
    black,
    alignment=@primitive.StrokeAlignment::Center,
  )
  let s_outside = @primitive.StrokeStyle::solid(
    10.0,
    black,
    alignment=@primitive.StrokeAlignment::Outside,
  )
  let s_inside = @primitive.StrokeStyle::solid(
    10.0,
    black,
    alignment=@primitive.StrokeAlignment::Inside,
  )

  // Center (band [-5, +5] around x=0)
  assert_true(rect_path.contains_stroke(@math.Vec2::new(-3.0, 50.0), s_center))
  assert_true(rect_path.contains_stroke(@math.Vec2::new(3.0, 50.0), s_center))
  assert_false(rect_path.contains_stroke(@math.Vec2::new(-6.0, 50.0), s_center))
  assert_false(rect_path.contains_stroke(@math.Vec2::new(6.0, 50.0), s_center))

  // Outside (band [-10, 0) outside fill)
  assert_true(rect_path.contains_stroke(@math.Vec2::new(-8.0, 50.0), s_outside))
  assert_true(rect_path.contains_stroke(@math.Vec2::new(-2.0, 50.0), s_outside))
  assert_false(rect_path.contains_stroke(@math.Vec2::new(2.0, 50.0), s_outside))
  assert_false(rect_path.contains_stroke(@math.Vec2::new(-11.0, 50.0), s_outside))

  // Outside miter corner at (-8, -8) hits Miter, misses Bevel
  assert_true(rect_path.contains_stroke(@math.Vec2::new(-8.0, -8.0), s_outside))
  assert_false(
    rect_path.contains_stroke(
      @math.Vec2::new(-8.0, -8.0),
      s_outside.with_join(@primitive.StrokeJoin::Bevel),
    ),
  )

  // Inside (band [0, 10] inside fill)
  assert_true(rect_path.contains_stroke(@math.Vec2::new(8.0, 50.0), s_inside))
  assert_true(rect_path.contains_stroke(@math.Vec2::new(2.0, 50.0), s_inside))
  assert_false(rect_path.contains_stroke(@math.Vec2::new(-2.0, 50.0), s_inside))
  assert_false(rect_path.contains_stroke(@math.Vec2::new(11.0, 50.0), s_inside))

  // Pure open path falls back to Center (r = 5) for both Inside and Outside
  let open_line = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 50.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 50.0)),
  ])
  assert_true(open_line.contains_stroke(@math.Vec2::new(50.0, 54.0), s_outside))
  assert_false(open_line.contains_stroke(@math.Vec2::new(50.0, 56.0), s_outside))
  assert_true(open_line.contains_stroke(@math.Vec2::new(50.0, 54.0), s_inside))
  assert_false(open_line.contains_stroke(@math.Vec2::new(50.0, 56.0), s_inside))
}

///|
test "R-03 stroke_bounds preserves 1D axis-aligned segments, miter apexes, and curves" {
  let black = @math.Color::black()

  // 1. 1D horizontal segment: bounds() is empty, stroke_bounds() is exact non-empty
  let h_line = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(10.0, 20.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(110.0, 20.0)),
  ])
  assert_eq(h_line.bounds(), @math.Rect::empty())
  let h_butt = h_line.stroke_bounds(
    @primitive.StrokeStyle::solid(4.0, black, cap=@primitive.StrokeCap::Butt),
  )
  assert_eq(h_butt, @math.Rect::new(10.0, 18.0, 100.0, 4.0))
  let h_square = h_line.stroke_bounds(
    @primitive.StrokeStyle::solid(4.0, black, cap=@primitive.StrokeCap::Square),
  )
  assert_eq(h_square, @math.Rect::new(8.0, 18.0, 104.0, 4.0))
  let h_round = h_line.stroke_bounds(
    @primitive.StrokeStyle::solid(4.0, black, cap=@primitive.StrokeCap::Round),
  )
  assert_eq(h_round, @math.Rect::new(8.0, 18.0, 104.0, 4.0))

  // 2. 1D vertical segment
  let v_line = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(20.0, 10.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(20.0, 110.0)),
  ])
  assert_eq(v_line.bounds(), @math.Rect::empty())
  assert_eq(
    v_line.stroke_bounds(@primitive.StrokeStyle::solid(6.0, black)),
    @math.Rect::new(17.0, 10.0, 6.0, 100.0),
  )

  // 3. Sharp hairpin miter apex included in stroke_bounds when within limit, clipped when over limit
  let hairpin = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(0.0, 20.0)),
  ])
  let sb_bevel = hairpin.stroke_bounds(
    @primitive.StrokeStyle::solid(
      20.0,
      black,
      join=@primitive.StrokeJoin::Miter,
      miter_limit=4.0,
    ),
  )
  let sb_miter = hairpin.stroke_bounds(
    @primitive.StrokeStyle::solid(
      20.0,
      black,
      join=@primitive.StrokeJoin::Miter,
      miter_limit=11.0,
    ),
  )
  assert_true(sb_bevel.max_x() < 105.0)
  assert_true(sb_miter.max_x() > 200.0)

  // 4. Curved circle stroke_bounds includes full analytic radius + half-width
  let circle = @primitive.VectorPath::from_circle(@math.Vec2::new(50.0, 50.0), 30.0)
  let cb = circle.stroke_bounds(@primitive.StrokeStyle::solid(10.0, black))
  assert_true(cb.contains_rect(@math.Rect::new(15.0, 15.0, 70.0, 70.0)))

  // 5. Degenerate closed dot stroke_bounds
  let dot = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(50.0, 50.0)),
    @primitive.PathCommand::Close,
  ])
  assert_eq(
    dot.stroke_bounds(@primitive.StrokeStyle::solid(10.0, black, cap=@primitive.StrokeCap::Butt)),
    @math.Rect::empty(),
  )
  assert_eq(
    dot.stroke_bounds(@primitive.StrokeStyle::solid(10.0, black, cap=@primitive.StrokeCap::Round)),
    @math.Rect::new(45.0, 45.0, 10.0, 10.0),
  )
}

///|
test "adversarial stroke joins at explicit-close seam, sqrt(2) miter boundary, diagonal caps, and curved strokes" {
  let black = @math.Color::black()

  // 1. Closed triangle whose last LineTo duplicates MoveTo before Close:
  // join at the start/close corner (0, 0) must still render Miter cleanly.
  let dup_close_tri = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(0.0, 100.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::Close,
  ])
  let s_miter = @primitive.StrokeStyle::solid(20.0, black, join=@primitive.StrokeJoin::Miter)
  let s_bevel = @primitive.StrokeStyle::solid(20.0, black, join=@primitive.StrokeJoin::Bevel)
  // At 90-degree corner (0, 0), outer miter apex is (-10, -10); (-8, -8) hits Miter, misses Bevel
  assert_true(dup_close_tri.contains_stroke(@math.Vec2::new(-8.0, -8.0), s_miter))
  assert_false(dup_close_tri.contains_stroke(@math.Vec2::new(-8.0, -8.0), s_bevel))

  // 2. Exact sqrt(2) ~= 1.41421356 miter_limit boundary on a 90-degree corner
  let s_below_sqrt2 = @primitive.StrokeStyle::solid(
    20.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=1.41,
  )
  let s_above_sqrt2 = @primitive.StrokeStyle::solid(
    20.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=1.42,
  )
  assert_false(
    dup_close_tri.contains_stroke(@math.Vec2::new(-8.0, -8.0), s_below_sqrt2),
  )
  assert_true(
    dup_close_tri.contains_stroke(@math.Vec2::new(-8.0, -8.0), s_above_sqrt2),
  )

  // 3. Diagonal 45-degree line Square cap extends to 100 + 10*sqrt(2) ~= 114.142
  let diag = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(100.0, 100.0)),
  ])
  let diag_sq_bounds = diag.stroke_bounds(
    @primitive.StrokeStyle::solid(20.0, black, cap=@primitive.StrokeCap::Square),
  )
  let diag_rd_bounds = diag.stroke_bounds(
    @primitive.StrokeStyle::solid(20.0, black, cap=@primitive.StrokeCap::Round),
  )
  let diag_bt_bounds = diag.stroke_bounds(
    @primitive.StrokeStyle::solid(20.0, black, cap=@primitive.StrokeCap::Butt),
  )
  let expected_sq_max = 100.0 + 10.0 * 2.0.sqrt()
  let expected_bt_max = 100.0 + 10.0 / 2.0.sqrt()
  assert_true(approx_eq(diag_sq_bounds.max_x(), expected_sq_max, 1.0e-9))
  assert_true(approx_eq(diag_rd_bounds.max_x(), 110.0, 1.0e-9))
  assert_true(approx_eq(diag_bt_bounds.max_x(), expected_bt_max, 1.0e-9))
  // Point near diagonal Square cap corner (112, 101) hits Square, misses Round/Butt
  assert_true(
    diag.contains_stroke(
      @math.Vec2::new(112.0, 101.0),
      @primitive.StrokeStyle::solid(20.0, black, cap=@primitive.StrokeCap::Square),
    ),
  )
  assert_false(
    diag.contains_stroke(
      @math.Vec2::new(112.0, 101.0),
      @primitive.StrokeStyle::solid(20.0, black, cap=@primitive.StrokeCap::Round),
    ),
  )

  // 4. Curved circle stroke containment under Center, Inside, Outside alignments
  let circle = @primitive.VectorPath::from_circle(@math.Vec2::new(0.0, 0.0), 50.0)
  let c_center = @primitive.StrokeStyle::solid(10.0, black, alignment=@primitive.StrokeAlignment::Center)
  let c_outside = @primitive.StrokeStyle::solid(10.0, black, alignment=@primitive.StrokeAlignment::Outside)
  let c_inside = @primitive.StrokeStyle::solid(10.0, black, alignment=@primitive.StrokeAlignment::Inside)
  assert_true(circle.contains_stroke(@math.Vec2::new(54.0, 0.0), c_center))
  assert_true(circle.contains_stroke(@math.Vec2::new(46.0, 0.0), c_center))
  assert_false(circle.contains_stroke(@math.Vec2::new(56.0, 0.0), c_center))
  assert_true(circle.contains_stroke(@math.Vec2::new(58.0, 0.0), c_outside))
  assert_false(circle.contains_stroke(@math.Vec2::new(48.0, 0.0), c_outside))
  assert_true(circle.contains_stroke(@math.Vec2::new(42.0, 0.0), c_inside))
  assert_false(circle.contains_stroke(@math.Vec2::new(52.0, 0.0), c_inside))

  // 5. Post-Close continuation subpath starts from previous subpath_start
  let post_close = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(20.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(20.0, 20.0)),
    @primitive.PathCommand::Close,
    @primitive.PathCommand::LineTo(@math.Vec2::new(-20.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(-20.0, -20.0)),
    @primitive.PathCommand::Close,
  ])
  assert_true(post_close.contains_fill(@math.Vec2::new(15.0, 5.0)))
  assert_true(post_close.contains_fill(@math.Vec2::new(-15.0, -5.0)))
  assert_false(post_close.contains_fill(@math.Vec2::new(-15.0, 5.0)))
  assert_eq(post_close.bounds(), @math.Rect::new(-20.0, -20.0, 40.0, 40.0))
}

///|
test "C1-D01 regression: bounded join hit-testing for near-degenerate bends, 1e7 px coords, and tiny widths" {
  let black = @math.Color::black()

  // 1. ADV-1b: 1e7 px + ordinary width=10 + near-180 foldback
  let adv1b = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(1.0e7, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(1.0e7 + 100.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(1.0e7, 1.0e-8)),
  ])
  let s1_bevel = @primitive.StrokeStyle::solid(
    10.0,
    black,
    join=@primitive.StrokeJoin::Bevel,
  )
  let s1_miter = @primitive.StrokeStyle::solid(
    10.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=4.0,
  )
  let s1_round = @primitive.StrokeStyle::solid(
    10.0,
    black,
    join=@primitive.StrokeJoin::Round,
  )
  let far1_pos = @math.Vec2::new(1.0e7 + 100.0, 500000.0)
  let far1_neg = @math.Vec2::new(1.0e7 + 100.0, -500000.0)
  assert_false(adv1b.contains_stroke(far1_pos, s1_bevel))
  assert_false(adv1b.contains_stroke(far1_neg, s1_bevel))
  assert_false(adv1b.contains_stroke(far1_pos, s1_miter))
  assert_false(adv1b.contains_stroke(far1_neg, s1_miter))
  assert_false(adv1b.contains_stroke(far1_pos, s1_round))
  // Just outside Bevel/Miter foldback tip (x = 1e7 + 101, y = 0): Round hits, Bevel/Miter miss
  let tip1 = @math.Vec2::new(1.0e7 + 101.0, 0.0)
  assert_true(adv1b.contains_stroke(tip1, s1_round))
  assert_true(adv1b.stroke_bounds(s1_round).contains_point(tip1))
  assert_false(adv1b.contains_stroke(tip1, s1_bevel))
  assert_false(adv1b.contains_stroke(tip1, s1_miter))
  // Just past max radius r=5 (y = 5.01): all miss
  assert_false(
    adv1b.contains_stroke(@math.Vec2::new(1.0e7 + 100.0, 5.01), s1_bevel),
  )
  assert_false(
    adv1b.contains_stroke(@math.Vec2::new(1.0e7 + 100.0, 5.01), s1_miter),
  )

  // 2. ADV-2: normal coords + tiny width=1e-4 + near-180 foldback
  let adv2 = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(0.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(1000.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(0.0, 1.0e-8)),
  ])
  let s2_bevel = @primitive.StrokeStyle::solid(
    1.0e-4,
    black,
    join=@primitive.StrokeJoin::Bevel,
  )
  let s2_miter = @primitive.StrokeStyle::solid(
    1.0e-4,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=4.0,
  )
  assert_false(adv2.contains_stroke(@math.Vec2::new(1000.0, 500000.0), s2_bevel))
  assert_false(adv2.contains_stroke(@math.Vec2::new(1000.0, -500000.0), s2_bevel))
  assert_false(adv2.contains_stroke(@math.Vec2::new(1000.0, 500000.0), s2_miter))
  assert_false(adv2.contains_stroke(@math.Vec2::new(1000.0, 1.0e-3), s2_bevel))
  // Interior of segment body still hits and stays inside stroke_bounds
  let hit2 = @math.Vec2::new(500.0, 0.0)
  assert_true(adv2.contains_stroke(hit2, s2_bevel))
  assert_true(adv2.stroke_bounds(s2_bevel).contains_point(hit2))

  // 3. ADV-7: 1e7 px + tiny width=2e-4 + near-straight bend
  let adv7 = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(1.0e7 - 1000.0, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(1.0e7, 0.0)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(1.0e7 + 1000.0, 2.0e-3)),
  ])
  let s7_miter = @primitive.StrokeStyle::solid(
    2.0e-4,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=4.0,
  )
  let s7_bevel = @primitive.StrokeStyle::solid(
    2.0e-4,
    black,
    join=@primitive.StrokeJoin::Bevel,
  )
  assert_false(adv7.contains_stroke(@math.Vec2::new(1.0e7, -500000.0), s7_miter))
  assert_false(adv7.contains_stroke(@math.Vec2::new(1.0e7, 500000.0), s7_miter))
  assert_false(adv7.contains_stroke(@math.Vec2::new(1.0e7, -500000.0), s7_bevel))
  assert_false(adv7.contains_stroke(@math.Vec2::new(1.0e7, -2.0e-4), s7_miter))
  let hit7 = @math.Vec2::new(1.0e7, -0.5e-4)
  assert_true(adv7.contains_stroke(hit7, s7_miter))
  assert_true(adv7.stroke_bounds(s7_miter).contains_point(hit7))

  // 4. 1e7 px shifted normal 90-degree corner preserves exact Miter/Round/Bevel precision
  let off = 1.0e7
  let big_corner = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(off, off)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(off + 100.0, off)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(off + 100.0, off + 100.0)),
  ])
  let sb = @primitive.StrokeStyle::solid(20.0, black, join=@primitive.StrokeJoin::Bevel)
  let sr = @primitive.StrokeStyle::solid(20.0, black, join=@primitive.StrokeJoin::Round)
  let sm = @primitive.StrokeStyle::solid(20.0, black, join=@primitive.StrokeJoin::Miter)

  let p_bevel = @math.Vec2::new(off + 103.0, off - 3.0)
  let p_round = @math.Vec2::new(off + 106.0, off - 6.0)
  let p_miter = @math.Vec2::new(off + 109.0, off - 9.0)
  let p_out = @math.Vec2::new(off + 111.0, off - 11.0)

  assert_true(big_corner.contains_stroke(p_bevel, sb))
  assert_true(big_corner.stroke_bounds(sb).contains_point(p_bevel))
  assert_false(big_corner.contains_stroke(p_round, sb))
  assert_true(big_corner.contains_stroke(p_round, sr))
  assert_true(big_corner.stroke_bounds(sr).contains_point(p_round))
  assert_false(big_corner.contains_stroke(p_miter, sr))
  assert_true(big_corner.contains_stroke(p_miter, sm))
  assert_true(big_corner.stroke_bounds(sm).contains_point(p_miter))
  assert_false(big_corner.contains_stroke(p_out, sm))

  // 5. 1e7 px shifted sharp acute corner with Miter within limit vs degraded to Bevel,
  // plus closed-path Inside/Outside/Center alignments and stroke_bounds containment
  let big_tri = @primitive.VectorPath::new([
    @primitive.PathCommand::MoveTo(@math.Vec2::new(off, off)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(off + 100.0, off)),
    @primitive.PathCommand::LineTo(@math.Vec2::new(off, off + 20.0)),
    @primitive.PathCommand::Close,
  ])
  let s_low = @primitive.StrokeStyle::solid(
    20.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=4.0,
    alignment=@primitive.StrokeAlignment::Center,
  )
  let s_high = @primitive.StrokeStyle::solid(
    20.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=11.0,
    alignment=@primitive.StrokeAlignment::Center,
  )
  let s_out_high = s_high.with_alignment(@primitive.StrokeAlignment::Outside)
  let s_in_high = s_high.with_alignment(@primitive.StrokeAlignment::Inside)

  let spike_pt = @math.Vec2::new(off + 150.0, off - 5.0)
  assert_false(big_tri.contains_stroke(spike_pt, s_low))
  assert_true(big_tri.contains_stroke(spike_pt, s_high))
  assert_true(big_tri.stroke_bounds(s_high).contains_point(spike_pt))
  assert_true(big_tri.contains_stroke(spike_pt, s_out_high))
  assert_true(big_tri.stroke_bounds(s_out_high).contains_point(spike_pt))
  assert_false(big_tri.contains_stroke(spike_pt, s_in_high))
  // Far beyond miter_limit * r (11 * 10 = 110 -> x > off + 210): must miss
  assert_false(
    big_tri.contains_stroke(@math.Vec2::new(off + 250.0, off - 10.0), s_high),
  )
  assert_false(
    big_tri.contains_stroke(@math.Vec2::new(off + 100.0, off + 500000.0), s_out_high),
  )
}

///|
test "C1-D01 adversarial sweep: CW/CCW near-180 & near-0 bends across scales, joins, alignments, and stroke_bounds invariant" {
  let black = @math.Color::black()
  let joins : Array[@primitive.StrokeJoin] = [
    @primitive.StrokeJoin::Miter,
    @primitive.StrokeJoin::Round,
    @primitive.StrokeJoin::Bevel,
  ]
  let aligns : Array[@primitive.StrokeAlignment] = [
    @primitive.StrokeAlignment::Center,
    @primitive.StrokeAlignment::Inside,
    @primitive.StrokeAlignment::Outside,
  ]
  let offsets : Array[Double] = [0.0, 1.0e3, 1.0e7]
  let widths : Array[Double] = [1.0e-4, 10.0]

  // Near-180 foldbacks (both CW +dy and CCW -dy across turn ~ 1e-13 .. 1e-8)
  // and near-0 micro-bends (dot ~ 1 - 1e-11)
  let eps_list : Array[Double] = [1.0e-10, 1.0e-8, 1.0e-6, -1.0e-8, -1.0e-6]
  for oi = 0; oi < offsets.length(); oi = oi + 1 {
    let ox = offsets[oi]
    for ei = 0; ei < eps_list.length(); ei = ei + 1 {
      let eps = eps_list[ei]
      let fold_open = @primitive.VectorPath::new([
        @primitive.PathCommand::MoveTo(@math.Vec2::new(ox, 0.0)),
        @primitive.PathCommand::LineTo(@math.Vec2::new(ox + 1000.0, 0.0)),
        @primitive.PathCommand::LineTo(@math.Vec2::new(ox, eps)),
      ])
      let fold_closed = @primitive.VectorPath::new([
        @primitive.PathCommand::MoveTo(@math.Vec2::new(ox, 0.0)),
        @primitive.PathCommand::LineTo(@math.Vec2::new(ox + 1000.0, 0.0)),
        @primitive.PathCommand::LineTo(@math.Vec2::new(ox, eps)),
        @primitive.PathCommand::Close,
      ])
      let micro_bend = @primitive.VectorPath::new([
        @primitive.PathCommand::MoveTo(@math.Vec2::new(ox - 1000.0, 0.0)),
        @primitive.PathCommand::LineTo(@math.Vec2::new(ox, 0.0)),
        @primitive.PathCommand::LineTo(@math.Vec2::new(ox + 1000.0, eps * 1.0e4)),
      ])
      let paths : Array[@primitive.VectorPath] = [
        fold_open, fold_closed, micro_bend,
      ]
      for pi = 0; pi < paths.length(); pi = pi + 1 {
        let p = paths[pi]
        let vx = if pi == 2 { ox } else { ox + 1000.0 }
        for wi = 0; wi < widths.length(); wi = wi + 1 {
          let w = widths[wi]
          for ji = 0; ji < joins.length(); ji = ji + 1 {
            for ai = 0; ai < aligns.length(); ai = ai + 1 {
              let st = @primitive.StrokeStyle::solid(
                w,
                black,
                join=joins[ji],
                miter_limit=4.0,
                alignment=aligns[ai],
              )
              let sb = p.stroke_bounds(st)
              // Far probes along vertex axes and diagonals must NEVER hit
              let probes : Array[@math.Vec2] = [
                @math.Vec2::new(vx, 500000.0),
                @math.Vec2::new(vx, -500000.0),
                @math.Vec2::new(vx + 500000.0, 0.0),
                @math.Vec2::new(vx - 500000.0, 0.0),
                @math.Vec2::new(vx + w * 5.0, w * 5.0),
                @math.Vec2::new(vx, w * 5.0),
                @math.Vec2::new(vx, -w * 5.0),
                // Near-vertex probes: if contains_stroke is true, stroke_bounds MUST contain it
                @math.Vec2::new(vx, 0.0),
                @math.Vec2::new(vx, w * 0.25),
                @math.Vec2::new(vx, -w * 0.25),
                @math.Vec2::new(vx + w * 0.25, 0.0),
              ]
              for qi = 0; qi < probes.length(); qi = qi + 1 {
                let q = probes[qi]
                let hit = p.contains_stroke(q, st)
                if qi < 7 {
                  assert_false(hit)
                }
                if hit {
                  assert_false(sb.is_empty())
                  assert_true(
                    q.x() >= sb.min_x() &&
                    q.x() <= sb.max_x() &&
                    q.y() >= sb.min_y() &&
                    q.y() <= sb.max_y(),
                  )
                }
              }
            }
          }
        }
      }
    }
  }
}
