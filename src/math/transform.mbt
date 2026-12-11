///|
/// Double-precision 3x2 2D affine transformation matrix acting on column vectors:
///
/// ```
/// | a  c  e |   | x |   | a*x + c*y + e |
/// | b  d  f | * | y | = | b*x + d*y + f |
/// | 0  0  1 |   | 1 |   |       1       |
/// ```
///
/// Coordinate convention follows FluxionLab L2: top-left origin `(0, 0)`, `+X`
/// right, `+Y` down, positive rotation angles clockwise in radians. All stored
/// components are guaranteed finite with `-0.0` canonicalized to `+0.0`.
#valtype
#derive(Eq, Hash, Debug)
pub struct Transform2D {
  priv a : Double
  priv b : Double
  priv c : Double
  priv d : Double
  priv e : Double
  priv f : Double
}

///|
/// Returns the 2D identity matrix.
pub fn Transform2D::identity() -> Transform2D {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, e: 0.0, f: 0.0, }
}

///|
/// Constructs a `Transform2D` from explicit components `(a, b, c, d, e, f)`,
/// sanitizing non-finite values and `-0.0` to `0.0`.
pub fn Transform2D::from_components(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
  f : Double,
) -> Transform2D {
  {
    a: sanitize_finite(a),
    b: sanitize_finite(b),
    c: sanitize_finite(c),
    d: sanitize_finite(d),
    e: sanitize_finite(e),
    f: sanitize_finite(f),
  }
}

///|
/// Pure translation matrix by `(dx, dy)`.
pub fn Transform2D::translate(dx : Double, dy : Double) -> Transform2D {
  {
    a: 1.0,
    b: 0.0,
    c: 0.0,
    d: 1.0,
    e: sanitize_finite(dx),
    f: sanitize_finite(dy),
  }
}

///|
/// Pure translation matrix by `offset`.
pub fn Transform2D::translate_vec(offset : Vec2) -> Transform2D {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, e: offset.x(), f: offset.y(), }
}

///|
/// Non-uniform scaling matrix by `(sx, sy)`.
pub fn Transform2D::scale(sx : Double, sy : Double) -> Transform2D {
  {
    a: sanitize_finite(sx),
    b: 0.0,
    c: 0.0,
    d: sanitize_finite(sy),
    e: 0.0,
    f: 0.0,
  }
}

///|
/// Uniform scaling matrix by `s`.
pub fn Transform2D::scale_uniform(s : Double) -> Transform2D {
  let factor = sanitize_finite(s)
  { a: factor, b: 0.0, c: 0.0, d: factor, e: 0.0, f: 0.0, }
}

///|
/// Clockwise rotation matrix in radians (`+PI/2` maps `(1, 0)` to `(0, 1)` in
/// the Y-down coordinate system). Non-finite angles canonicalize to `0.0`
/// (identity).
pub fn Transform2D::rotate(radians : Double) -> Transform2D {
  let angle = sanitize_finite(radians)
  if angle == 0.0 {
    return Transform2D::identity()
  }
  let c = sanitize_finite(@core_math.cos(angle))
  let s = sanitize_finite(@core_math.sin(angle))
  { a: c, b: s, c: sanitize_finite(-s), d: c, e: 0.0, f: 0.0, }
}

///|
/// Skew (shear) matrix specified by angles `(angle_x, angle_y)` in radians
/// (`c = tan(angle_x)`, `b = tan(angle_y)`). Non-finite angles or non-finite
/// tangents sanitize safely to `0.0`.
pub fn Transform2D::skew(angle_x : Double, angle_y : Double) -> Transform2D {
  let kx = if angle_x.is_finite() {
    sanitize_finite(@core_math.tan(angle_x))
  } else {
    0.0
  }
  let ky = if angle_y.is_finite() {
    sanitize_finite(@core_math.tan(angle_y))
  } else {
    0.0
  }
  { a: 1.0, b: ky, c: kx, d: 1.0, e: 0.0, f: 0.0, }
}

///|
/// Skew (shear) matrix specified directly by linear shear factors `(kx, ky)`
/// (`x' = x + kx * y`, `y' = ky * x + y`).
pub fn Transform2D::skew_factors(kx : Double, ky : Double) -> Transform2D {
  {
    a: 1.0,
    b: sanitize_finite(ky),
    c: sanitize_finite(kx),
    d: 1.0,
    e: 0.0,
    f: 0.0,
  }
}

///|
/// Matrix component `a` (X scale / cosine).
pub fn Transform2D::a(self : Transform2D) -> Double {
  self.a
}

///|
/// Matrix component `b` (Y skew / sine).
pub fn Transform2D::b(self : Transform2D) -> Double {
  self.b
}

///|
/// Matrix component `c` (X skew / -sine).
pub fn Transform2D::c(self : Transform2D) -> Double {
  self.c
}

///|
/// Matrix component `d` (Y scale / cosine).
pub fn Transform2D::d(self : Transform2D) -> Double {
  self.d
}

///|
/// Matrix component `e` (X translation).
pub fn Transform2D::e(self : Transform2D) -> Double {
  self.e
}

///|
/// Matrix component `f` (Y translation).
pub fn Transform2D::f(self : Transform2D) -> Double {
  self.f
}

///|
/// Translation X component alias (`self.e()`).
pub fn Transform2D::tx(self : Transform2D) -> Double {
  self.e
}

///|
/// Translation Y component alias (`self.f()`).
pub fn Transform2D::ty(self : Transform2D) -> Double {
  self.f
}

///|
/// Translation vector `(e, f)`.
pub fn Transform2D::translation(self : Transform2D) -> Vec2 {
  Vec2::new(self.e, self.f)
}

///|
/// Returns `true` when this matrix is strictly the identity matrix.
pub fn Transform2D::is_identity(self : Transform2D) -> Bool {
  self.a == 1.0 &&
  self.b == 0.0 &&
  self.c == 0.0 &&
  self.d == 1.0 &&
  self.e == 0.0 &&
  self.f == 0.0
}

///|
/// Returns `true` when the linear part is the identity (`a == 1, b == 0,
/// c == 0, d == 1`), enabling multiplication-free translation fast paths.
pub fn Transform2D::is_translation_only(self : Transform2D) -> Bool {
  self.a == 1.0 && self.b == 0.0 && self.c == 0.0 && self.d == 1.0
}

///|
/// Determinant `a * d - b * c` of the 2x2 linear part, sanitized to finite.
pub fn Transform2D::determinant(self : Transform2D) -> Double {
  sanitize_finite(self.a * self.d - self.b * self.c)
}

///|
/// Standard column-vector matrix multiplication `self * other`, satisfying
/// `self.mul(other).transform_point(p) == self.transform_point(other.transform_point(p))`.
pub fn Transform2D::mul(self : Transform2D, other : Transform2D) -> Transform2D {
  if self.is_identity() {
    return other
  }
  if other.is_identity() {
    return self
  }
  if self.is_translation_only() && other.is_translation_only() {
    return {
      a: 1.0,
      b: 0.0,
      c: 0.0,
      d: 1.0,
      e: sanitize_finite(self.e + other.e),
      f: sanitize_finite(self.f + other.f),
    }
  }
  {
    a: sanitize_finite(self.a * other.a + self.c * other.b),
    b: sanitize_finite(self.b * other.a + self.d * other.b),
    c: sanitize_finite(self.a * other.c + self.c * other.d),
    d: sanitize_finite(self.b * other.c + self.d * other.d),
    e: sanitize_finite(self.a * other.e + self.c * other.f + self.e),
    f: sanitize_finite(self.b * other.e + self.d * other.f + self.f),
  }
}

///|
pub impl Mul for Transform2D with fn mul(
  self : Transform2D,
  other : Transform2D,
) -> Transform2D {
  self.mul(other)
}

///|
/// Alias for column-vector matrix composition `self.mul(other)`.
pub fn Transform2D::compose(
  self : Transform2D,
  other : Transform2D,
) -> Transform2D {
  self.mul(other)
}

///|
/// Applies `local_transform` around an arbitrary anchor point `origin`:
/// `translate(origin) * local_transform * translate(-origin)`.
///
/// Computed in factored form `(1 - a) * ox - c * oy + e` to prevent
/// catastrophic cancellation when `origin` lies at large coordinates.
pub fn Transform2D::around_origin(
  origin : Vec2,
  local_transform : Transform2D,
) -> Transform2D {
  if origin.is_zero() || local_transform.is_translation_only() {
    return local_transform
  }
  let ox = origin.x()
  let oy = origin.y()
  {
    a: local_transform.a,
    b: local_transform.b,
    c: local_transform.c,
    d: local_transform.d,
    e: sanitize_finite(
      (1.0 - local_transform.a) * ox -
      local_transform.c * oy +
      local_transform.e,
    ),
    f: sanitize_finite(
      (1.0 - local_transform.d) * oy -
      local_transform.b * ox +
      local_transform.f,
    ),
  }
}

///|
/// Singularity-safe matrix inversion.
///
/// Returns `None` when the matrix is singular, nearly singular relative to its
/// Frobenius norm squared (`|det| <= 1e-12 * norm_sq`), has an underflowing
/// determinant (`|det| <= 1e-300`), or when any inverse component overflows to
/// a non-finite value. Never produces `NaN` or `Infinity`.
pub fn Transform2D::inverse(self : Transform2D) -> Transform2D? {
  if self.is_translation_only() {
    return Some({
      a: 1.0,
      b: 0.0,
      c: 0.0,
      d: 1.0,
      e: sanitize_finite(-self.e),
      f: sanitize_finite(-self.f),
    })
  }
  let det = self.a * self.d - self.b * self.c
  let norm_sq = self.a * self.a +
    self.b * self.b +
    self.c * self.c +
    self.d * self.d
  if !det.is_finite() ||
    !norm_sq.is_finite() ||
    det.abs() <= 1.0e-300 ||
    det.abs() <= 1.0e-12 * norm_sq {
    return None
  }
  let inv_det = 1.0 / det
  if !inv_det.is_finite() {
    return None
  }
  let ia = self.d * inv_det
  let ib = -self.b * inv_det
  let ic = -self.c * inv_det
  let id = self.a * inv_det
  let ie = -(ia * self.e + ic * self.f)
  let if_ = -(ib * self.e + id * self.f)
  if !ia.is_finite() ||
    !ib.is_finite() ||
    !ic.is_finite() ||
    !id.is_finite() ||
    !ie.is_finite() ||
    !if_.is_finite() {
    return None
  }
  Some({
    a: sanitize_finite(ia),
    b: sanitize_finite(ib),
    c: sanitize_finite(ic),
    d: sanitize_finite(id),
    e: sanitize_finite(ie),
    f: sanitize_finite(if_),
  })
}

///|
/// Transforms a 2D point `(x, y)` through this affine matrix.
pub fn Transform2D::transform_point(self : Transform2D, pt : Vec2) -> Vec2 {
  if self.is_translation_only() {
    Vec2::new(pt.x() + self.e, pt.y() + self.f)
  } else {
    Vec2::new(
      self.a * pt.x() + self.c * pt.y() + self.e,
      self.b * pt.x() + self.d * pt.y() + self.f,
    )
  }
}

///|
/// Transforms a 2D direction/displacement vector through the linear 2x2 part
/// only (ignoring translation `(e, f)`).
pub fn Transform2D::transform_vector(self : Transform2D, vec : Vec2) -> Vec2 {
  if self.is_translation_only() {
    vec
  } else {
    Vec2::new(
      self.a * vec.x() + self.c * vec.y(),
      self.b * vec.x() + self.d * vec.y(),
    )
  }
}

///|
/// Transforms an axis-aligned rectangle and returns the tight axis-aligned
/// bounding box enclosing all four transformed corners.
///
/// Empty rectangles always remain `Rect::empty()`. Pure translations use a
/// multiplication-free fast path; overflowing or degenerate (collapsed) results
/// safely canonicalize to `Rect::empty()`.
pub fn Transform2D::transform_rect_aabb(
  self : Transform2D,
  rect : Rect,
) -> Rect {
  if rect.is_empty() {
    return Rect::empty()
  }
  if self.is_translation_only() {
    return rect.translate_xy(self.e, self.f)
  }
  let l = rect.min_x()
  let t = rect.min_y()
  let r = rect.max_x()
  let b = rect.max_y()

  let x0 = self.a * l + self.c * t + self.e
  let y0 = self.b * l + self.d * t + self.f
  let x1 = self.a * r + self.c * t + self.e
  let y1 = self.b * r + self.d * t + self.f
  let x2 = self.a * l + self.c * b + self.e
  let y2 = self.b * l + self.d * b + self.f
  let x3 = self.a * r + self.c * b + self.e
  let y3 = self.b * r + self.d * b + self.f

  if !x0.is_finite() ||
    !y0.is_finite() ||
    !x1.is_finite() ||
    !y1.is_finite() ||
    !x2.is_finite() ||
    !y2.is_finite() ||
    !x3.is_finite() ||
    !y3.is_finite() {
    return Rect::empty()
  }
  let min_x = x0.min(x1).min(x2.min(x3))
  let min_y = y0.min(y1).min(y2.min(y3))
  let max_x = x0.max(x1).max(x2.max(x3))
  let max_y = y0.max(y1).max(y2.max(y3))
  Rect::from_ltrb(min_x, min_y, max_x, max_y)
}
