///|
fn approx(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
test "GradientStop clamps offsets and sanitizes NaN/Inf/-0.0" {
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let nan = @double.not_a_number
  let pos_inf = @double.infinity
  let neg_inf = @double.neg_infinity

  let s_zero = @primitive.GradientStop::new(0.0, red)
  let s_neg_zero = @primitive.GradientStop::new(-0.0, red)
  let s_nan = @primitive.GradientStop::new(nan, red)
  let s_inf = @primitive.GradientStop::new(pos_inf, red)
  let s_neg_inf = @primitive.GradientStop::new(neg_inf, red)
  let s_below = @primitive.GradientStop::new(-0.25, red)
  let s_above = @primitive.GradientStop::new(1.75, red)
  let s_mid = @primitive.GradientStop::new(0.4, red)

  assert_eq(s_zero.offset(), 0.0)
  assert_eq(s_neg_zero, s_zero)
  assert_eq(s_nan, s_zero)
  assert_eq(s_inf, s_zero)
  assert_eq(s_neg_inf, s_zero)
  assert_eq(s_below, s_zero)
  assert_eq(s_above.offset(), 1.0)
  assert_eq(s_mid.offset(), 0.4)
  assert_eq(s_mid.color(), red)
}

///|
test "LinearGradient & RadialGradient sanitize params and prevent array alias mutation" {
  let nan = @double.not_a_number
  let pos_inf = @double.infinity
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let blue = @math.Color::from_rgb(0.0, 0.0, 1.0)
  let clear = @math.Color::transparent()

  let stops = [
    @primitive.GradientStop::new(0.0, red),
    @primitive.GradientStop::new(1.0, blue),
  ]
  let lg = @primitive.LinearGradient::new(
    @math.Vec2::new(0.0, 0.0),
    @math.Vec2::new(100.0, 0.0),
    stops,
  )
  let rg = @primitive.RadialGradient::new(
    @math.Vec2::new(50.0, 50.0),
    40.0,
    stops,
  )

  // Mutating input array after construction must not alter gradients
  stops[0] = @primitive.GradientStop::new(0.5, clear)
  stops.push(@primitive.GradientStop::new(1.0, clear))
  assert_eq(lg.stop_count(), 2)
  assert_eq(lg.stops()[0].color(), red)
  assert_eq(rg.stop_count(), 2)
  assert_eq(rg.stops()[0].color(), red)

  // Mutating returned stops() copy must not alter internal state
  let out_stops = lg.stops()
  out_stops.clear()
  assert_eq(lg.stop_count(), 2)
  let out_rg_stops = rg.stops()
  out_rg_stops.clear()
  assert_eq(rg.stop_count(), 2)

  // RadialGradient non-finite / negative / -0.0 radius sanitization
  let rg_zero = @primitive.RadialGradient::new(@math.Vec2::zero(), 0.0, [
    @primitive.GradientStop::new(0.0, red),
  ])
  let rg_nan = @primitive.RadialGradient::new(@math.Vec2::zero(), nan, [
    @primitive.GradientStop::new(0.0, red),
  ])
  let rg_inf = @primitive.RadialGradient::new(@math.Vec2::zero(), pos_inf, [
    @primitive.GradientStop::new(0.0, red),
  ])
  let rg_neg = @primitive.RadialGradient::new(@math.Vec2::zero(), -15.0, [
    @primitive.GradientStop::new(0.0, red),
  ])
  let rg_neg0 = @primitive.RadialGradient::new(@math.Vec2::zero(), -0.0, [
    @primitive.GradientStop::new(0.0, red),
  ])
  assert_eq(rg_nan, rg_zero)
  assert_eq(rg_inf, rg_zero)
  assert_eq(rg_neg, rg_zero)
  assert_eq(rg_neg0, rg_zero)
  assert_eq(rg_zero.radius(), 0.0)
  assert_false(rg_zero.is_visible())

  // Visibility checks
  assert_true(lg.is_visible())
  assert_true(rg.is_visible())
  assert_false(
    @primitive.LinearGradient::new(@math.Vec2::zero(), @math.Vec2::new(10.0, 0.0), []).is_visible(),
  )
  assert_false(
    @primitive.LinearGradient::new(@math.Vec2::zero(), @math.Vec2::new(10.0, 0.0), [
      @primitive.GradientStop::new(0.0, clear),
      @primitive.GradientStop::new(1.0, clear),
    ]).is_visible(),
  )
  assert_false(
    @primitive.RadialGradient::new(@math.Vec2::zero(), 20.0, [
      @primitive.GradientStop::new(0.0, clear),
    ]).is_visible(),
  )
}

///|
test "Paint variants, visibility, Eq/Hash, and BlendMode distinctness" {
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let clear = @math.Color::transparent()

  let p_none = @primitive.Paint::none()
  let p_clear = @primitive.Paint::solid(clear)
  let p_red = @primitive.Paint::solid(red)
  let p_lin = @primitive.Paint::linear_gradient(
    @math.Vec2::zero(),
    @math.Vec2::new(10.0, 0.0),
    [@primitive.GradientStop::new(0.0, red)],
  )
  let p_rad = @primitive.Paint::radial_gradient(
    @math.Vec2::zero(),
    10.0,
    [@primitive.GradientStop::new(0.0, red)],
  )

  assert_true(p_none.is_none())
  assert_false(p_none.is_visible())
  assert_false(p_clear.is_none())
  assert_false(p_clear.is_visible())
  assert_true(p_red.is_visible())
  assert_true(p_lin.is_visible())
  assert_true(p_rad.is_visible())

  // Map keys via Eq + Hash
  let paint_map : Map[@primitive.Paint, Int32] = Map([])
  paint_map[p_none] = 1
  paint_map[p_red] = 2
  paint_map[p_lin] = 3
  paint_map[p_rad] = 4
  assert_eq(paint_map.get(@primitive.Paint::None), Some(1))
  assert_eq(paint_map.get(@primitive.Paint::Solid(red)), Some(2))
  assert_eq(paint_map.get(p_lin), Some(3))
  assert_eq(paint_map.get(p_rad), Some(4))

  // All 10 BlendMode variants are distinct
  let modes : Array[@primitive.BlendMode] = [
    @primitive.BlendMode::Normal,
    @primitive.BlendMode::Multiply,
    @primitive.BlendMode::Screen,
    @primitive.BlendMode::Overlay,
    @primitive.BlendMode::Darken,
    @primitive.BlendMode::Lighten,
    @primitive.BlendMode::PlusLighter,
    @primitive.BlendMode::SrcIn,
    @primitive.BlendMode::DstIn,
    @primitive.BlendMode::Clear,
  ]
  let mode_map : Map[@primitive.BlendMode, Int32] = Map([])
  for i = 0; i < modes.length(); i = i + 1 {
    mode_map[modes[i]] = i
  }
  assert_eq(mode_map.length(), 10)
}

///|
test "StrokeStyle sanitization, builders, and outset formulas" {
  let nan = @double.not_a_number
  let pos_inf = @double.infinity
  let neg_inf = @double.neg_infinity
  let black = @math.Color::black()

  let s_default = @primitive.StrokeStyle::solid(10.0, black)
  assert_eq(s_default.width(), 10.0)
  assert_eq(s_default.cap(), @primitive.StrokeCap::Butt)
  assert_eq(s_default.join(), @primitive.StrokeJoin::Miter)
  assert_eq(s_default.miter_limit(), 4.0)
  assert_eq(s_default.alignment(), @primitive.StrokeAlignment::Center)
  assert_true(s_default.is_visible())

  // Width sanitization
  let s_w0 = @primitive.StrokeStyle::solid(0.0, black)
  assert_eq(@primitive.StrokeStyle::solid(-5.0, black), s_w0)
  assert_eq(@primitive.StrokeStyle::solid(-0.0, black), s_w0)
  assert_eq(@primitive.StrokeStyle::solid(nan, black), s_w0)
  assert_eq(@primitive.StrokeStyle::solid(pos_inf, black), s_w0)
  assert_eq(@primitive.StrokeStyle::solid(neg_inf, black), s_w0)
  assert_false(s_w0.is_visible())
  assert_false(@primitive.StrokeStyle::new(4.0, @primitive.Paint::None).is_visible())

  // Miter limit sanitization: non-finite -> 4.0, < 1.0 -> 1.0
  assert_eq(
    @primitive.StrokeStyle::solid(4.0, black, miter_limit=nan).miter_limit(),
    4.0,
  )
  assert_eq(
    @primitive.StrokeStyle::solid(4.0, black, miter_limit=pos_inf).miter_limit(),
    4.0,
  )
  assert_eq(
    @primitive.StrokeStyle::solid(4.0, black, miter_limit=neg_inf).miter_limit(),
    4.0,
  )
  assert_eq(
    @primitive.StrokeStyle::solid(4.0, black, miter_limit=0.5).miter_limit(),
    1.0,
  )
  assert_eq(
    @primitive.StrokeStyle::solid(4.0, black, miter_limit=-2.0).miter_limit(),
    1.0,
  )
  assert_eq(
    @primitive.StrokeStyle::solid(4.0, black, miter_limit=10.0).miter_limit(),
    10.0,
  )

  // with_* updaters sanitize properly
  let updated = s_default
    .with_width(8.0)
    .with_cap(@primitive.StrokeCap::Square)
    .with_join(@primitive.StrokeJoin::Bevel)
    .with_miter_limit(0.25)
    .with_alignment(@primitive.StrokeAlignment::Outside)
  assert_eq(updated.width(), 8.0)
  assert_eq(updated.cap(), @primitive.StrokeCap::Square)
  assert_eq(updated.join(), @primitive.StrokeJoin::Bevel)
  assert_eq(updated.miter_limit(), 1.0)
  assert_eq(updated.alignment(), @primitive.StrokeAlignment::Outside)

  // box_outset
  assert_eq(s_default.box_outset(), 5.0)
  assert_eq(s_default.with_alignment(@primitive.StrokeAlignment::Inside).box_outset(), 0.0)
  assert_eq(s_default.with_alignment(@primitive.StrokeAlignment::Outside).box_outset(), 10.0)
  assert_eq(s_w0.box_outset(), 0.0)

  // effective_path_outset: closed vs open alignment fallback and cap/join factors
  let s_bevel_butt = @primitive.StrokeStyle::solid(
    10.0,
    black,
    cap=@primitive.StrokeCap::Butt,
    join=@primitive.StrokeJoin::Bevel,
    alignment=@primitive.StrokeAlignment::Inside,
  )
  assert_eq(s_bevel_butt.effective_path_outset(true), 0.0)
  assert_eq(s_bevel_butt.effective_path_outset(false), 5.0)

  let s_outside_miter = @primitive.StrokeStyle::solid(
    10.0,
    black,
    cap=@primitive.StrokeCap::Butt,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=4.0,
    alignment=@primitive.StrokeAlignment::Outside,
  )
  assert_eq(s_outside_miter.effective_path_outset(true), 40.0)
  assert_eq(s_outside_miter.effective_path_outset(false), 20.0)

  let s_square_small_miter = @primitive.StrokeStyle::solid(
    10.0,
    black,
    cap=@primitive.StrokeCap::Square,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=1.2,
    alignment=@primitive.StrokeAlignment::Center,
  )
  assert_true(
    approx(
      s_square_small_miter.effective_path_outset(false),
      5.0 * 1.4142135623730951,
      1.0e-12,
    ),
  )
}

///|
test "BoxShadow sanitization, clockwise outset_edges, and local_bounds" {
  let nan = @double.not_a_number
  let pos_inf = @double.infinity
  let black = @math.Color::black()
  let clear = @math.Color::transparent()

  // Sanitization of non-finite / negative blur and non-finite spread
  let sh_clean = @primitive.BoxShadow::new(@math.Vec2::zero(), 0.0, 0.0, black)
  let sh_dirty = @primitive.BoxShadow::new(
    @math.Vec2::new(nan, -0.0),
    -4.0,
    pos_inf,
    black,
  )
  assert_eq(sh_dirty, sh_clean)
  assert_eq(
    @primitive.BoxShadow::new(@math.Vec2::zero(), nan, -0.0, black),
    sh_clean,
  )

  // L-01 verified clockwise Edges::new(top, right, bottom, left) ordering
  let sh_pos_off = @primitive.BoxShadow::new(
    @math.Vec2::new(10.0, 20.0),
    0.0,
    0.0,
    black,
  )
  assert_eq(sh_pos_off.outset_edges(), @math.Edges::new(0.0, 10.0, 20.0, 0.0))

  let sh_neg_off = @primitive.BoxShadow::new(
    @math.Vec2::new(-10.0, -20.0),
    0.0,
    0.0,
    black,
  )
  assert_eq(sh_neg_off.outset_edges(), @math.Edges::new(20.0, 0.0, 0.0, 10.0))

  // Combined offset + spread + 3x blur extent
  let sh_full = @primitive.BoxShadow::new(
    @math.Vec2::new(6.0, -4.0),
    5.0,
    2.0,
    black,
  )
  assert_eq(sh_full.blur_extent(), 15.0)
  // e = 2 + 15 = 17; top = 17 - (-4) = 21, right = 17 + 6 = 23, bottom = 17 + (-4) = 13, left = 17 - 6 = 11
  assert_eq(sh_full.outset_edges(), @math.Edges::new(21.0, 23.0, 13.0, 11.0))

  let box_rect = @math.Rect::new(0.0, 0.0, 100.0, 50.0)
  let lb = sh_full.local_bounds(box_rect)
  // spread: (-2, -2, 104, 54) -> translate (6, -4): (4, -6, 104, 54) -> inflate 15: (-11, -21, 134, 84)
  assert_eq(lb, @math.Rect::new(-11.0, -21.0, 134.0, 84.0))
  assert_true(box_rect.outset(sh_full.outset_edges()).contains_rect(lb))

  // Inset and transparent shadows produce zero outset and empty local_bounds
  let sh_inset = @primitive.BoxShadow::new(
    @math.Vec2::new(10.0, 10.0),
    8.0,
    4.0,
    black,
    inset=true,
  )
  assert_true(sh_inset.inset())
  assert_true(sh_inset.is_visible())
  assert_eq(sh_inset.outset_edges(), @math.Edges::zero())
  assert_eq(sh_inset.local_bounds(box_rect), @math.Rect::empty())

  let sh_clear = @primitive.BoxShadow::new(
    @math.Vec2::new(10.0, 10.0),
    8.0,
    4.0,
    clear,
  )
  assert_false(sh_clear.is_visible())
  assert_eq(sh_clear.outset_edges(), @math.Edges::zero())
  assert_eq(sh_clear.local_bounds(box_rect), @math.Rect::empty())

  // Negative spread collapsing box to empty yields empty local_bounds even with positive blur
  let sh_collapse = @primitive.BoxShadow::new(
    @math.Vec2::new(5.0, 5.0),
    10.0,
    -25.0,
    black,
  )
  assert_eq(sh_collapse.spread_radius(), -25.0)
  assert_eq(sh_collapse.local_bounds(box_rect), @math.Rect::empty())

  // Partial negative spread shrinks cleanly
  let sh_shrink = @primitive.BoxShadow::new(
    @math.Vec2::new(5.0, 0.0),
    0.0,
    -10.0,
    black,
  )
  assert_eq(
    sh_shrink.local_bounds(box_rect),
    @math.Rect::new(15.0, 10.0, 80.0, 30.0),
  )

  // Empty box rect yields empty shadow bounds
  assert_eq(sh_full.local_bounds(@math.Rect::empty()), @math.Rect::empty())
}
