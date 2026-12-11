///|
fn assert_approx(actual : Double, expected : Double, tol : Double) -> Unit raise {
  assert_true((actual - expected).abs() <= tol)
}

///|
test "Vec2 construction, NaN/Inf/-0.0 sanitization, and arithmetic" {
  let nan = @double.not_a_number
  let inf = @double.infinity
  let ninf = @double.neg_infinity

  assert_eq(@math.Vec2::try_new(nan, 1.0), None)
  assert_eq(@math.Vec2::try_new(1.0, inf), None)
  assert_eq(@math.Vec2::try_new(ninf, 0.0), None)
  assert_eq(@math.Vec2::try_new(-0.0, 2.5), Some(@math.Vec2::new(0.0, 2.5)))

  // -0.0 canonicalized to +0.0 bit-for-bit
  let nz = @math.Vec2::new(-0.0, -0.0)
  assert_eq(nz, @math.Vec2::zero())
  assert_eq(Hash::hash(nz), Hash::hash(@math.Vec2::zero()))
  assert_eq(nz.x().reinterpret_as_int64(), 0L)
  assert_eq(nz.y().reinterpret_as_int64(), 0L)
  assert_true(nz.is_zero())

  // Non-finite inputs sanitized to 0.0 and Eq remains reflexive
  let sanitized = @math.Vec2::new(nan, inf)
  assert_eq(sanitized, @math.Vec2::zero())
  assert_true(sanitized.is_finite())
  assert_eq(@math.Vec2::splat(ninf), @math.Vec2::zero())

  let a = @math.Vec2::new(3.0, 4.0)
  let b = @math.Vec2::new(-1.0, 2.0)
  assert_eq(a + b, @math.Vec2::new(2.0, 6.0))
  assert_eq(a.add(b), @math.Vec2::new(2.0, 6.0))
  assert_eq(a - b, @math.Vec2::new(4.0, 2.0))
  assert_eq(a.sub(b), @math.Vec2::new(4.0, 2.0))
  assert_eq(-a, @math.Vec2::new(-3.0, -4.0))
  assert_eq(a.neg(), @math.Vec2::new(-3.0, -4.0))
  assert_eq(a.scale(2.5), @math.Vec2::new(7.5, 10.0))
  assert_eq(a.dot(b), 5.0)
  assert_eq(a.cross(b), 10.0)
  assert_eq(a.length_squared(), 25.0)
  assert_eq(a.length(), 5.0)
  assert_eq(a.distance_squared(@math.Vec2::new(0.0, 0.0)), 25.0)
  assert_eq(a.distance(@math.Vec2::new(0.0, 0.0)), 5.0)
  assert_eq(a.normalize(), @math.Vec2::new(0.6, 0.8))
  assert_eq(@math.Vec2::zero().normalize(), @math.Vec2::zero())
  assert_eq(a.min(b), @math.Vec2::new(-1.0, 2.0))
  assert_eq(a.max(b), @math.Vec2::new(3.0, 4.0))
  assert_eq(b.abs(), @math.Vec2::new(1.0, 2.0))

  // lerp boundaries & non-finite t guard
  assert_eq(a.lerp(b, 0.0), a)
  assert_eq(a.lerp(b, 1.0), b)
  assert_eq(a.lerp(b, 0.5), @math.Vec2::new(1.0, 3.0))
  assert_eq(a.lerp(b, nan), a)
  assert_eq(a.lerp(b, inf), a)

  // Large-coordinate hypot stability and scalar overflow boundary (L-01)
  let huge = @math.Vec2::new(1.0e200, 1.0e200)
  assert_true(huge.length().is_finite())
  assert_approx(huge.length(), 1.4142135623730951e200, 1.0e186)
  let huge_dist = @math.Vec2::new(-1.0e200, 0.0).distance(
    @math.Vec2::new(1.0e200, 0.0),
  )
  assert_true(huge_dist.is_finite())
  assert_approx(huge_dist, 2.0e200, 1.0e186)

  assert_eq(a.scale(nan), @math.Vec2::zero())
  assert_eq(a.scale(inf), @math.Vec2::zero())
  assert_eq(a.scale(ninf), @math.Vec2::zero())
  let overflowed = @math.Vec2::new(1.0e308, 1.0e308).scale(2.0)
  assert_true(overflowed.is_finite())
  assert_eq(overflowed, @math.Vec2::zero())
  assert_eq(overflowed, overflowed)

  // Inf - Inf cancellation inside dot/cross must sanitize to finite 0.0 (zero NaN)
  let huge_pos = @math.Vec2::new(1.0e200, 1.0e200)
  let huge_mix = @math.Vec2::new(1.0e200, -1.0e200)
  assert_true(huge_pos.dot(huge_mix).is_finite())
  assert_eq(huge_pos.dot(huge_mix), 0.0)
  assert_true(huge_pos.cross(huge_pos).is_finite())
  assert_eq(huge_pos.cross(huge_pos), 0.0)
}

///|
test "Size non-negative finite invariants and operations" {
  let nan = @double.not_a_number
  let inf = @double.infinity

  assert_eq(@math.Size::new(-5.0, 10.0), @math.Size::new(0.0, 10.0))
  assert_eq(@math.Size::new(nan, inf), @math.Size::zero())
  assert_eq(@math.Size::splat(-3.0), @math.Size::zero())
  assert_true(@math.Size::new(10.0, 0.0).is_empty())
  assert_true(@math.Size::zero().is_empty())

  let s = @math.Size::new(12.0, 8.0)
  assert_false(s.is_empty())
  assert_true(s.is_finite())
  assert_eq(s.width(), 12.0)
  assert_eq(s.height(), 8.0)
  assert_eq(s.area(), 96.0)
  assert_eq(s.perimeter(), 40.0)
  assert_eq(s.scale(0.5), @math.Size::new(6.0, 4.0))
  assert_eq(s.scale(-2.0), @math.Size::zero())
  assert_eq(s.scale(nan), @math.Size::zero())
  assert_eq(s.min(@math.Size::new(10.0, 20.0)), @math.Size::new(10.0, 8.0))
  assert_eq(s.max(@math.Size::new(10.0, 20.0)), @math.Size::new(12.0, 20.0))
  assert_eq(s.to_vec2(), @math.Vec2::new(12.0, 8.0))
}

///|
test "Edges signed, non-negative clamp, and non-finite sanitization (L-01)" {
  let nan = @double.not_a_number
  let inf = @double.infinity

  let z = @math.Edges::zero()
  assert_true(z.is_zero())
  assert_eq(z.horizontal(), 0.0)
  assert_eq(z.vertical(), 0.0)

  let e = @math.Edges::new(1.0, 2.0, 3.0, 4.0)
  assert_eq(e.top(), 1.0)
  assert_eq(e.right(), 2.0)
  assert_eq(e.bottom(), 3.0)
  assert_eq(e.left(), 4.0)
  assert_eq(e.horizontal(), 6.0)
  assert_eq(e.vertical(), 4.0)

  // Signed negative edges are preserved; clamp_non_negative clamps them to 0
  let signed = @math.Edges::new(-2.0, 5.0, -3.5, 4.0)
  assert_eq(signed.top(), -2.0)
  assert_eq(signed.bottom(), -3.5)
  assert_eq(signed.clamp_non_negative(), @math.Edges::new(0.0, 5.0, 0.0, 4.0))

  // Non-finite and -0.0 sanitized to +0.0
  let bad = @math.Edges::new(nan, inf, -0.0, @double.neg_infinity)
  assert_eq(bad, @math.Edges::zero())
  assert_eq(bad.bottom().reinterpret_as_int64(), 0L)

  assert_eq(@math.Edges::all(3.0), @math.Edges::new(3.0, 3.0, 3.0, 3.0))
  assert_eq(
    @math.Edges::symmetric(6.0, 2.0),
    @math.Edges::new(2.0, 6.0, 2.0, 6.0),
  )
  assert_eq(e + signed, @math.Edges::new(-1.0, 7.0, -0.5, 8.0))
  assert_eq(e.max(signed), @math.Edges::new(1.0, 5.0, 3.0, 4.0))
}

///|
test "Color clamping, RGBA8 exhaustive roundtrip, 0xRRGGBBAA packing, and premultiplied alpha" {
  let nan = @double.not_a_number
  let inf = @double.infinity

  assert_true(@math.Color::transparent().is_transparent())
  assert_false(@math.Color::transparent().is_opaque())
  assert_true(@math.Color::black().is_opaque())
  assert_true(@math.Color::white().is_opaque())

  // Clamping and non-finite guards
  let clamped = @math.Color::from_rgba(-0.5, 1.5, nan, inf)
  assert_eq(clamped, @math.Color::from_rgba(0.0, 1.0, 0.0, 0.0))
  assert_true(clamped.is_transparent())
  assert_eq(@math.Color::from_rgba8(-10, 300, 128, 255).to_rgba8(), (0, 255, 128, 255))

  // Exhaustive 0..=255 RGBA8 lossless roundtrip
  for c = 0; c <= 255; c = c + 1 {
    let col = @math.Color::from_rgba8(c, 255 - c, c, (c * 3) % 256)
    assert_eq(col.to_rgba8(), (c, 255 - c, c, (c * 3) % 256))
  }

  // Locked 0xRRGGBBAA byte order (L-02)
  let packed : UInt32 = 0x1234_5678U
  let unpacked = @math.Color::from_u32_rgba(packed)
  assert_eq(unpacked.to_rgba8(), (0x12, 0x34, 0x56, 0x78))
  assert_eq(unpacked.to_u32_rgba(), packed)
  assert_eq(@math.Color::from_rgb8(0xAA, 0xBB, 0xCC).to_u32_rgba(), 0xAABB_CCFFU)

  // Opacity modification & stacking without 8-bit drift
  let base = @math.Color::from_rgba(0.8, 0.4, 0.2, 0.8)
  let half = base.multiply_opacity(0.5)
  assert_approx(half.a(), 0.4, 1.0e-12)
  assert_eq(base.with_alpha(0.0).is_transparent(), true)
  assert_eq(base.multiply_opacity(nan).a(), 0.0)
  assert_eq(base.multiply_opacity(2.0).a(), 0.8)

  // Straight <-> premultiplied roundtrip and zero-alpha / overflow safety
  let straight = @math.Color::from_rgba(0.8, 0.4, 0.2, 0.5)
  let (pr, pg, pb, pa) = straight.to_premultiplied()
  assert_approx(pr, 0.4, 1.0e-12)
  assert_approx(pg, 0.2, 1.0e-12)
  assert_approx(pb, 0.1, 1.0e-12)
  assert_approx(pa, 0.5, 1.0e-12)
  let restored = @math.Color::from_premultiplied(pr, pg, pb, pa)
  assert_approx(restored.r(), 0.8, 1.0e-12)
  assert_approx(restored.g(), 0.4, 1.0e-12)
  assert_approx(restored.b(), 0.2, 1.0e-12)
  assert_approx(restored.a(), 0.5, 1.0e-12)
  assert_eq(straight.to_premultiplied_rgba8(), (102, 51, 26, 128))

  // Zero / negative / NaN alpha returns transparent with zero NaN
  assert_eq(@math.Color::from_premultiplied(0.5, 0.5, 0.5, 0.0), @math.Color::transparent())
  assert_eq(@math.Color::from_premultiplied(0.5, 0.5, 0.5, -0.2), @math.Color::transparent())
  assert_eq(@math.Color::from_premultiplied(nan, inf, 0.5, nan), @math.Color::transparent())

  // Premultiplied channel exceeding tiny alpha saturates to 1.0 cleanly (no Inf/NaN)
  let sat = @math.Color::from_premultiplied(0.5, 0.25, 0.0, 1.0e-320)
  assert_eq(sat.r(), 1.0)
  assert_eq(sat.g(), 1.0)
  assert_eq(sat.b(), 0.0)
  assert_true(sat.a().is_finite())
}
