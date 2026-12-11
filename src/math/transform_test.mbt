///|
fn approx_eq(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
fn vec_approx_eq(a : @math.Vec2, b : @math.Vec2, eps : Double) -> Bool {
  approx_eq(a.x(), b.x(), eps) && approx_eq(a.y(), b.y(), eps)
}

///|
fn mat_approx_eq(
  m1 : @math.Transform2D,
  m2 : @math.Transform2D,
  eps : Double,
) -> Bool {
  approx_eq(m1.a(), m2.a(), eps) &&
  approx_eq(m1.b(), m2.b(), eps) &&
  approx_eq(m1.c(), m2.c(), eps) &&
  approx_eq(m1.d(), m2.d(), eps) &&
  approx_eq(m1.e(), m2.e(), eps) &&
  approx_eq(m1.f(), m2.f(), eps)
}

///|
fn assert_transform_finite(m : @math.Transform2D) -> Unit raise {
  assert_true(m.a().is_finite())
  assert_true(m.b().is_finite())
  assert_true(m.c().is_finite())
  assert_true(m.d().is_finite())
  assert_true(m.e().is_finite())
  assert_true(m.f().is_finite())
  assert_eq(m, m)
}

///|
test "Transform2D identity, predicates, accessors, and NaN/Inf/-0.0 sanitization" {
  let id = @math.Transform2D::identity()
  assert_true(id.is_identity())
  assert_true(id.is_translation_only())
  assert_eq(id.a(), 1.0)
  assert_eq(id.b(), 0.0)
  assert_eq(id.c(), 0.0)
  assert_eq(id.d(), 1.0)
  assert_eq(id.e(), 0.0)
  assert_eq(id.f(), 0.0)
  assert_eq(id.tx(), 0.0)
  assert_eq(id.ty(), 0.0)
  assert_eq(id.translation(), @math.Vec2::zero())
  assert_eq(id.determinant(), 1.0)

  let tr = @math.Transform2D::translate(12.5, -7.25)
  assert_false(tr.is_identity())
  assert_true(tr.is_translation_only())
  assert_eq(tr.tx(), 12.5)
  assert_eq(tr.ty(), -7.25)
  assert_eq(tr.translation(), @math.Vec2::new(12.5, -7.25))
  assert_eq(tr, @math.Transform2D::translate_vec(@math.Vec2::new(12.5, -7.25)))

  let sc = @math.Transform2D::scale(2.0, 3.0)
  assert_false(sc.is_identity())
  assert_false(sc.is_translation_only())
  assert_eq(sc.determinant(), 6.0)
  assert_eq(
    @math.Transform2D::scale_uniform(2.5),
    @math.Transform2D::scale(2.5, 2.5),
  )

  // Non-finite and -0.0 sanitization across constructors
  let nan = @double.not_a_number
  let inf = @double.infinity
  let ninf = @double.neg_infinity

  let m_bad = @math.Transform2D::from_components(
    nan, inf, ninf, -0.0, nan, -0.0,
  )
  assert_transform_finite(m_bad)
  assert_eq(
    m_bad,
    @math.Transform2D::from_components(0.0, 0.0, 0.0, 0.0, 0.0, 0.0),
  )
  assert_eq(m_bad.d().reinterpret_as_int64(), 0L)
  assert_eq(m_bad.f().reinterpret_as_int64(), 0L)

  let t_bad = @math.Transform2D::translate(nan, inf)
  assert_transform_finite(t_bad)
  assert_eq(t_bad, id)

  let r_bad = @math.Transform2D::rotate(nan)
  assert_transform_finite(r_bad)
  assert_eq(r_bad, id)
  assert_eq(@math.Transform2D::rotate(inf), id)
  assert_eq(@math.Transform2D::rotate(-0.0), id)

  let s_bad = @math.Transform2D::skew(nan, inf)
  assert_transform_finite(s_bad)
  assert_eq(s_bad, id)

  // Overflowing product sanitizes cleanly without NaN/Inf
  let huge_scale = @math.Transform2D::scale(1.0e200, 1.0e200)
  let overflowed = huge_scale.mul(huge_scale)
  assert_transform_finite(overflowed)
  assert_eq(overflowed.inverse(), None)

  // Eq & Hash as Map key
  let map : Map[@math.Transform2D, Int32] = Map([])
  map[tr] = 99
  assert_eq(map.get(tr), Some(99))
}

///|
test "Transform2D clockwise rotation, skew, composition order, around_origin, and vector transform" {
  let half_pi = @core_math.PI * 0.5
  let rot90 = @math.Transform2D::rotate(half_pi)

  // Y-down clockwise +PI/2: (1, 0) -> (0, 1), (0, 1) -> (-1, 0)
  assert_true(
    vec_approx_eq(
      rot90.transform_point(@math.Vec2::new(1.0, 0.0)),
      @math.Vec2::new(0.0, 1.0),
      1.0e-12,
    ),
  )
  assert_true(
    vec_approx_eq(
      rot90.transform_point(@math.Vec2::new(0.0, 1.0)),
      @math.Vec2::new(-1.0, 0.0),
      1.0e-12,
    ),
  )
  // Counter-clockwise -PI/2: (1, 0) -> (0, -1)
  let rot_neg90 = @math.Transform2D::rotate(-half_pi)
  assert_true(
    vec_approx_eq(
      rot_neg90.transform_point(@math.Vec2::new(1.0, 0.0)),
      @math.Vec2::new(0.0, -1.0),
      1.0e-12,
    ),
  )

  // Skew by angle vs direct factors
  let sk_angle = @math.Transform2D::skew(@core_math.PI * 0.25, 0.0)
  let sk_fact = @math.Transform2D::skew_factors(1.0, 0.0)
  assert_true(mat_approx_eq(sk_angle, sk_fact, 1.0e-12))
  assert_true(
    vec_approx_eq(
      sk_fact.transform_point(@math.Vec2::new(3.0, 4.0)),
      @math.Vec2::new(7.0, 4.0),
      1.0e-12,
    ),
  )

  // Composition law: (A * B)(p) == A(B(p))
  let m_a = @math.Transform2D::translate(30.0, -15.0) *
    @math.Transform2D::rotate(0.6)
  let m_b = @math.Transform2D::scale(2.5, -1.2) *
    @math.Transform2D::skew_factors(0.35, -0.2)
  let composed = m_a.compose(m_b)
  assert_eq(composed, m_a.mul(m_b))
  assert_eq(composed, m_a * m_b)

  let pt = @math.Vec2::new(17.5, -42.25)
  let via_composed = composed.transform_point(pt)
  let via_chain = m_a.transform_point(m_b.transform_point(pt))
  assert_true(vec_approx_eq(via_composed, via_chain, 1.0e-12))

  // transform_vector ignores translation
  let v = @math.Vec2::new(5.0, -3.0)
  let diff = composed.transform_point(v) -
    composed.transform_point(@math.Vec2::zero())
  assert_true(vec_approx_eq(composed.transform_vector(v), diff, 1.0e-12))

  // around_origin keeps anchor fixed and matches T(origin) * local * T(-origin)
  let origin = @math.Vec2::new(120.0, 80.0)
  let local_m = @math.Transform2D::rotate(half_pi) *
    @math.Transform2D::scale(2.0, 0.5)
  let around = @math.Transform2D::around_origin(origin, local_m)
  let explicit = @math.Transform2D::translate_vec(origin) *
    local_m *
    @math.Transform2D::translate_vec(-origin)
  assert_true(mat_approx_eq(around, explicit, 1.0e-12))
  assert_true(vec_approx_eq(around.transform_point(origin), origin, 1.0e-12))
  // Also verify around_origin when local_transform itself includes translation
  let local_with_tr = @math.Transform2D::translate(7.5, -3.25) * local_m
  let around_tr = @math.Transform2D::around_origin(origin, local_with_tr)
  let explicit_tr = @math.Transform2D::translate_vec(origin) *
    local_with_tr *
    @math.Transform2D::translate_vec(-origin)
  assert_true(mat_approx_eq(around_tr, explicit_tr, 1.0e-12))
  // Point (130, 80) = origin + (10, 0) -> scale(2, 0.5) -> (20, 0) -> rot90 -> (0, 20) -> (120, 100)
  assert_true(
    vec_approx_eq(
      around.transform_point(@math.Vec2::new(130.0, 80.0)),
      @math.Vec2::new(120.0, 100.0),
      1.0e-12,
    ),
  )

  // Large-coordinate pure translation around_origin preserves exact translation
  let big_origin = @math.Vec2::new(1.0e7, -1.0e7)
  let small_shift = @math.Transform2D::translate(0.125, -0.25)
  assert_eq(
    @math.Transform2D::around_origin(big_origin, small_shift),
    small_shift,
  )
}

///|
test "Transform2D compound inverse round-trip, small uniform scale, and singularity rejection" {
  // Full compound: translate * rotate * non-uniform scale * skew
  let compound = @math.Transform2D::translate(150.0, -220.0) *
    @math.Transform2D::rotate(1.13) *
    @math.Transform2D::scale(2.75, 0.4) *
    @math.Transform2D::skew_factors(0.45, -0.3)

  match compound.inverse() {
    None => fail("Expected compound matrix to be invertible")
    Some(inv) => {
      assert_transform_finite(inv)
      assert_true(
        mat_approx_eq(compound * inv, @math.Transform2D::identity(), 1.0e-12),
      )
      assert_true(
        mat_approx_eq(inv * compound, @math.Transform2D::identity(), 1.0e-12),
      )
      let samples : Array[@math.Vec2] = [
        @math.Vec2::zero(),
        @math.Vec2::new(42.5, -19.25),
        @math.Vec2::new(-1234.567, 8910.111),
      ]
      for p in samples {
        let roundtrip = inv.transform_point(compound.transform_point(p))
        assert_true(vec_approx_eq(roundtrip, p, 1.0e-9))
      }
    }
  }

  // Legitimate tiny uniform scale (scale-invariant conditioning accepts it!)
  let tiny = @math.Transform2D::scale(1.0e-7, 1.0e-7)
  match tiny.inverse() {
    None => fail("Expected scale(1e-7, 1e-7) to be invertible")
    Some(inv_tiny) => {
      assert_transform_finite(inv_tiny)
      assert_true(
        mat_approx_eq(tiny * inv_tiny, @math.Transform2D::identity(), 1.0e-12),
      )
      let p = @math.Vec2::new(321.5, -654.25)
      assert_true(
        vec_approx_eq(
          inv_tiny.transform_point(tiny.transform_point(p)),
          p,
          1.0e-9,
        ),
      )
    }
  }

  // Reflection (negative determinant) is invertible
  let reflect = @math.Transform2D::scale(1.0, -1.0) *
    @math.Transform2D::translate(10.0, 20.0)
  match reflect.inverse() {
    None => fail("Expected reflection matrix to be invertible")
    Some(inv_ref) =>
      assert_true(
        mat_approx_eq(reflect * inv_ref, @math.Transform2D::identity(), 1.0e-12),
      )
  }

  // Translation-only inverse canonicalizes -0.0 cleanly
  let id_inv = @math.Transform2D::identity().inverse()
  assert_eq(id_inv, Some(@math.Transform2D::identity()))
  match id_inv {
    Some(m) => {
      assert_eq(m.e().reinterpret_as_int64(), 0L)
      assert_eq(m.f().reinterpret_as_int64(), 0L)
    }
    None => fail("Identity must invert")
  }

  // Singular, rank-1, near-singular, ill-conditioned, and overflowing matrices return None
  let singulars : Array[@math.Transform2D] = [
    @math.Transform2D::scale(0.0, 1.0),
    @math.Transform2D::scale(1.0, 0.0),
    @math.Transform2D::scale(0.0, 0.0),
    @math.Transform2D::from_components(2.0, 4.0, 3.0, 6.0, 10.0, 20.0), // rank 1
    @math.Transform2D::scale(1.0e8, 1.0e-19), // ill-conditioned
    @math.Transform2D::scale(1.0, 1.0e-15), // ill-conditioned anisotropy
    @math.Transform2D::skew_factors(1.0, 1.0), // singular det == 0
    @math.Transform2D::skew(@core_math.PI * 0.25, @core_math.PI * 0.25), // near-zero det from tan(PI/4)^2 == 1
    @math.Transform2D::skew_factors(1.0e7, 0.0), // extreme shear condition number
    @math.Transform2D::skew(@core_math.PI * 0.5, 0.0), // near-asymptote tan(PI/2)
    @math.Transform2D::scale(1.0e-160, 1.0e-160), // det underflow <= 1e-300
    @math.Transform2D::from_components(1.0e-7, 0.0, 0.0, 1.0e-7, 1.0e305, 0.0), // inverse tx overflow
    @math.Transform2D::from_components(
      @double.not_a_number, 0.0, 0.0, 1.0, 0.0, 0.0,
    ),
  ]
  for m in singulars {
    assert_transform_finite(m)
    assert_eq(m.inverse(), None)
  }
}

///|
test "Transform2D preserves Double precision at 1e7 px large coordinates" {
  // Simulate 10,000,000 px virtual scroll / infinite canvas with compound transform
  let big_t = @math.Transform2D::translate(1.0e7, -1.0e7) *
    @math.Transform2D::rotate(0.75) *
    @math.Transform2D::scale(1.5, 0.8) *
    @math.Transform2D::skew_factors(0.15, -0.1)

  match big_t.inverse() {
    None => fail("Expected large-coordinate transform to invert")
    Some(inv) => {
      let pts : Array[@math.Vec2] = [
        @math.Vec2::new(0.0, 0.0),
        @math.Vec2::new(1.0e7 + 12.345, -1.0e7 - 67.89),
        @math.Vec2::new(-5.0e6 + 0.125, 8.0e6 + 0.375),
      ]
      for p in pts {
        let world = big_t.transform_point(p)
        let back = inv.transform_point(world)
        assert_true(vec_approx_eq(back, p, 1.0e-6))
      }
    }
  }

  // Pure translation at 1e7 px has exact sub-pixel fidelity
  let scroll = @math.Transform2D::translate(1.0e7, -1.0e7)
  let local_pt = @math.Vec2::new(12.25, 34.75)
  let moved = scroll.transform_point(local_pt)
  assert_eq(moved, @math.Vec2::new(1.0e7 + 12.25, -1.0e7 + 34.75))
  match scroll.inverse() {
    Some(inv) => assert_eq(inv.transform_point(moved), local_pt)
    None => fail("Pure translation must invert")
  }
}

///|
test "Transform2D transform_rect_aabb preserves empty rect and computes tight bounds" {
  let empty = @math.Rect::empty()
  let r = @math.Rect::new(10.0, 20.0, 30.0, 40.0)

  // Empty invariance under every transform
  assert_eq(@math.Transform2D::identity().transform_rect_aabb(empty), empty)
  assert_eq(
    @math.Transform2D::translate(100.0, 200.0).transform_rect_aabb(empty),
    empty,
  )
  assert_eq(@math.Transform2D::rotate(0.7).transform_rect_aabb(empty), empty)
  assert_eq(
    @math.Transform2D::scale(2.0, 3.0).transform_rect_aabb(empty),
    empty,
  )
  assert_eq(
    @math.Transform2D::scale(0.0, 0.0).transform_rect_aabb(empty),
    empty,
  )

  // Translation fast path matches Rect::translate_xy exactly
  let t = @math.Transform2D::translate(1.0e7, -50.5)
  assert_eq(t.transform_rect_aabb(r), r.translate_xy(1.0e7, -50.5))

  // 45-degree rotation of 10x10 square centered at origin [-5, 5] x [-5, 5]
  let centered = @math.Rect::new(-5.0, -5.0, 10.0, 10.0)
  let rot45 = @math.Transform2D::rotate(@core_math.PI * 0.25)
  let aabb45 = rot45.transform_rect_aabb(centered)
  let half_diag = 5.0 * 2.0.sqrt()
  assert_true(approx_eq(aabb45.min_x(), -half_diag, 1.0e-12))
  assert_true(approx_eq(aabb45.min_y(), -half_diag, 1.0e-12))
  assert_true(approx_eq(aabb45.max_x(), half_diag, 1.0e-12))
  assert_true(approx_eq(aabb45.max_y(), half_diag, 1.0e-12))

  // Reflection (negative scale) yields positive-extent bounding box
  let refl = @math.Transform2D::scale(-2.0, -1.0)
  assert_eq(
    refl.transform_rect_aabb(r),
    @math.Rect::from_ltrb(-80.0, -60.0, -20.0, -20.0),
  )

  // General affine (negative rect + rotate + skew + translate) produces tight AABB over all 4 corners
  let neg_r = @math.Rect::new(-50.0, -30.0, 40.0, 20.0)
  let gen_m = @math.Transform2D::translate(15.0, -25.0) *
    @math.Transform2D::rotate(0.55) *
    @math.Transform2D::skew_factors(0.3, -0.2)
  let aabb_gen = gen_m.transform_rect_aabb(neg_r)
  let corners : Array[@math.Vec2] = [
    gen_m.transform_point(@math.Vec2::new(neg_r.min_x(), neg_r.min_y())),
    gen_m.transform_point(@math.Vec2::new(neg_r.max_x(), neg_r.min_y())),
    gen_m.transform_point(@math.Vec2::new(neg_r.min_x(), neg_r.max_y())),
    gen_m.transform_point(@math.Vec2::new(neg_r.max_x(), neg_r.max_y())),
  ]
  let mut c_min_x = corners[0].x()
  let mut c_min_y = corners[0].y()
  let mut c_max_x = corners[0].x()
  let mut c_max_y = corners[0].y()
  for c in corners {
    c_min_x = c_min_x.min(c.x())
    c_min_y = c_min_y.min(c.y())
    c_max_x = c_max_x.max(c.x())
    c_max_y = c_max_y.max(c.y())
  }
  assert_true(approx_eq(aabb_gen.min_x(), c_min_x, 1.0e-12))
  assert_true(approx_eq(aabb_gen.min_y(), c_min_y, 1.0e-12))
  assert_true(approx_eq(aabb_gen.max_x(), c_max_x, 1.0e-12))
  assert_true(approx_eq(aabb_gen.max_y(), c_max_y, 1.0e-12))

  // Singular collapse to zero area produces empty rect
  assert_eq(@math.Transform2D::scale(1.0, 0.0).transform_rect_aabb(r), empty)

  // Overflow during corner transformation safely returns empty rect (not corrupted 0-clamped box)
  let giant = @math.Rect::new(1.0e300, 1.0e300, 1.0e299, 1.0e299)
  assert_eq(
    @math.Transform2D::scale(1.0e20, 1.0e20).transform_rect_aabb(giant),
    empty,
  )
}
