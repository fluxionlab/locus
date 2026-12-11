///|
fn sanitize_finite(v : Double) -> Double {
  if !v.is_finite() || v == 0.0 {
    0.0
  } else {
    v
  }
}

///|
fn sanitize_non_negative(v : Double) -> Double {
  if !v.is_finite() || v <= 0.0 {
    0.0
  } else {
    v
  }
}

///|
fn clamp_unit(v : Double) -> Double {
  if !v.is_finite() || v <= 0.0 {
    0.0
  } else if v >= 1.0 {
    1.0
  } else {
    v
  }
}

///|
fn channel_to_u8(v : Double) -> Int32 {
  (clamp_unit(v) * 255.0).round().to_int().clamp(min=0, max=255)
}

///|
/// 2D point or vector in logical pixels (`+X` right, `+Y` down).
///
/// All constructed values are guaranteed finite with `-0.0` canonicalized to
/// `+0.0`.
#valtype
#derive(Eq, Hash, Debug)
pub struct Vec2 {
  priv x : Double
  priv y : Double
}

///|
/// Constructs a `Vec2`, sanitizing non-finite inputs and `-0.0` to `0.0`.
pub fn Vec2::new(x : Double, y : Double) -> Vec2 {
  { x: sanitize_finite(x), y: sanitize_finite(y) }
}

///|
/// Fallible constructor returning `None` if either component is `NaN` or
/// infinite. Finite `-0.0` components are canonicalized to `0.0`.
pub fn Vec2::try_new(x : Double, y : Double) -> Vec2? {
  if x.is_finite() && y.is_finite() {
    Some({ x: sanitize_finite(x), y: sanitize_finite(y) })
  } else {
    None
  }
}

///|
/// Returns the zero vector `(0.0, 0.0)`.
pub fn Vec2::zero() -> Vec2 {
  { x: 0.0, y: 0.0 }
}

///|
/// Constructs a `Vec2` with both components set to `sanitize_finite(v)`.
pub fn Vec2::splat(v : Double) -> Vec2 {
  let s = sanitize_finite(v)
  { x: s, y: s }
}

///|
/// X component in logical pixels.
pub fn Vec2::x(self : Vec2) -> Double {
  self.x
}

///|
/// Y component in logical pixels.
pub fn Vec2::y(self : Vec2) -> Double {
  self.y
}

///|
/// Returns `true` when both components are finite numbers.
pub fn Vec2::is_finite(self : Vec2) -> Bool {
  self.x.is_finite() && self.y.is_finite()
}

///|
/// Returns `true` when both components are zero.
pub fn Vec2::is_zero(self : Vec2) -> Bool {
  self.x == 0.0 && self.y == 0.0
}

///|
/// Component-wise addition with finite sanitization.
pub fn Vec2::add(self : Vec2, other : Vec2) -> Vec2 {
  Vec2::new(self.x + other.x, self.y + other.y)
}

///|
pub impl Add for Vec2 with add(self : Vec2, other : Vec2) -> Vec2 {
  self.add(other)
}

///|
/// Component-wise subtraction with finite sanitization.
pub fn Vec2::sub(self : Vec2, other : Vec2) -> Vec2 {
  Vec2::new(self.x - other.x, self.y - other.y)
}

///|
pub impl Sub for Vec2 with sub(self : Vec2, other : Vec2) -> Vec2 {
  self.sub(other)
}

///|
/// Component-wise negation with `-0.0` canonicalization.
pub fn Vec2::neg(self : Vec2) -> Vec2 {
  Vec2::new(-self.x, -self.y)
}

///|
pub impl Neg for Vec2 with neg(self : Vec2) -> Vec2 {
  self.neg()
}

///|
/// Scales both components by `factor`, sanitizing non-finite factors or
/// overflowing products to `0.0`.
pub fn Vec2::scale(self : Vec2, factor : Double) -> Vec2 {
  let f = sanitize_finite(factor)
  Vec2::new(self.x * f, self.y * f)
}

///|
/// 2D dot product `self.x * other.x + self.y * other.y`, sanitized to finite.
pub fn Vec2::dot(self : Vec2, other : Vec2) -> Double {
  sanitize_finite(self.x * other.x + self.y * other.y)
}

///|
/// 2D scalar cross product `self.x * other.y - self.y * other.x`, sanitized to
/// finite.
pub fn Vec2::cross(self : Vec2, other : Vec2) -> Double {
  sanitize_finite(self.x * other.y - self.y * other.x)
}

///|
/// Squared Euclidean length, sanitized to a non-negative finite number.
pub fn Vec2::length_squared(self : Vec2) -> Double {
  sanitize_non_negative(self.x * self.x + self.y * self.y)
}

///|
/// Euclidean length computed via `hypot` to avoid intermediate squaring
/// overflow on large coordinates.
pub fn Vec2::length(self : Vec2) -> Double {
  sanitize_non_negative(@core_math.hypot(self.x, self.y))
}

///|
/// Squared Euclidean distance between `self` and `other`.
pub fn Vec2::distance_squared(self : Vec2, other : Vec2) -> Double {
  let dx = self.x - other.x
  let dy = self.y - other.y
  sanitize_non_negative(dx * dx + dy * dy)
}

///|
/// Euclidean distance between `self` and `other`, computed via `hypot`.
pub fn Vec2::distance(self : Vec2, other : Vec2) -> Double {
  sanitize_non_negative(@core_math.hypot(self.x - other.x, self.y - other.y))
}

///|
/// Returns the unit vector along `self`, or `Vec2::zero()` when length is zero
/// or non-finite.
pub fn Vec2::normalize(self : Vec2) -> Vec2 {
  let len = self.length()
  if len <= 0.0 || !len.is_finite() {
    Vec2::zero()
  } else {
    Vec2::new(self.x / len, self.y / len)
  }
}

///|
/// Linearly interpolates from `self` toward `other` by `t`. Non-finite `t`
/// leaves `self` unchanged.
pub fn Vec2::lerp(self : Vec2, other : Vec2, t : Double) -> Vec2 {
  if !t.is_finite() || t == 0.0 {
    self
  } else if t == 1.0 {
    other
  } else {
    Vec2::new(
      self.x + (other.x - self.x) * t,
      self.y + (other.y - self.y) * t,
    )
  }
}

///|
/// Component-wise minimum.
pub fn Vec2::min(self : Vec2, other : Vec2) -> Vec2 {
  Vec2::new(self.x.min(other.x), self.y.min(other.y))
}

///|
/// Component-wise maximum.
pub fn Vec2::max(self : Vec2, other : Vec2) -> Vec2 {
  Vec2::new(self.x.max(other.x), self.y.max(other.y))
}

///|
/// Component-wise absolute value.
pub fn Vec2::abs(self : Vec2) -> Vec2 {
  Vec2::new(self.x.abs(), self.y.abs())
}

///|
/// Non-negative 2D extent `(width, height)` in logical pixels.
#valtype
#derive(Eq, Hash, Debug)
pub struct Size {
  priv width : Double
  priv height : Double
}

///|
/// Constructs a `Size`, clamping negative or non-finite components to `0.0`.
pub fn Size::new(width : Double, height : Double) -> Size {
  { width: sanitize_non_negative(width), height: sanitize_non_negative(height) }
}

///|
/// Returns the zero size `(0.0, 0.0)`.
pub fn Size::zero() -> Size {
  { width: 0.0, height: 0.0 }
}

///|
/// Constructs a square `Size` with both dimensions set to
/// `sanitize_non_negative(v)`.
pub fn Size::splat(v : Double) -> Size {
  let s = sanitize_non_negative(v)
  { width: s, height: s }
}

///|
/// Width in logical pixels (`>= 0.0`).
pub fn Size::width(self : Size) -> Double {
  self.width
}

///|
/// Height in logical pixels (`>= 0.0`).
pub fn Size::height(self : Size) -> Double {
  self.height
}

///|
/// Returns `true` when either dimension is zero.
pub fn Size::is_empty(self : Size) -> Bool {
  self.width <= 0.0 || self.height <= 0.0
}

///|
/// Returns `true` when both dimensions are finite.
pub fn Size::is_finite(self : Size) -> Bool {
  self.width.is_finite() && self.height.is_finite()
}

///|
/// Area `width * height`, sanitized to a non-negative finite value.
pub fn Size::area(self : Size) -> Double {
  sanitize_non_negative(self.width * self.height)
}

///|
/// Perimeter `2 * (width + height)`, sanitized to a non-negative finite value.
pub fn Size::perimeter(self : Size) -> Double {
  sanitize_non_negative(2.0 * (self.width + self.height))
}

///|
/// Scales both dimensions by `max(0.0, factor)`.
pub fn Size::scale(self : Size, factor : Double) -> Size {
  let f = sanitize_non_negative(factor)
  Size::new(self.width * f, self.height * f)
}

///|
/// Component-wise minimum size.
pub fn Size::min(self : Size, other : Size) -> Size {
  Size::new(self.width.min(other.width), self.height.min(other.height))
}

///|
/// Component-wise maximum size.
pub fn Size::max(self : Size, other : Size) -> Size {
  Size::new(self.width.max(other.width), self.height.max(other.height))
}

///|
/// Converts this size into a `Vec2(width, height)`.
pub fn Size::to_vec2(self : Size) -> Vec2 {
  Vec2::new(self.width, self.height)
}

///|
/// Four-sided edge extents (`top`, `right`, `bottom`, `left`) in logical pixels
/// used for padding, inset, outset, stroke/shadow ink bounds, and margins.
///
/// Signed finite values are allowed (non-finite inputs and `-0.0` are sanitized
/// to `0.0`); use `clamp_non_negative()` when strictly non-negative outsets are
/// required.
#valtype
#derive(Eq, Hash, Debug)
pub struct Edges {
  priv top : Double
  priv right : Double
  priv bottom : Double
  priv left : Double
}

///|
/// Constructs `Edges` in CSS clockwise order `(top, right, bottom, left)`.
pub fn Edges::new(
  top : Double,
  right : Double,
  bottom : Double,
  left : Double,
) -> Edges {
  {
    top: sanitize_finite(top),
    right: sanitize_finite(right),
    bottom: sanitize_finite(bottom),
    left: sanitize_finite(left),
  }
}

///|
/// Returns zero edges `(0.0, 0.0, 0.0, 0.0)`.
pub fn Edges::zero() -> Edges {
  { top: 0.0, right: 0.0, bottom: 0.0, left: 0.0 }
}

///|
/// Uniform edges on all four sides.
pub fn Edges::all(value : Double) -> Edges {
  let v = sanitize_finite(value)
  { top: v, right: v, bottom: v, left: v }
}

///|
/// Symmetric horizontal (`left`, `right`) and vertical (`top`, `bottom`) edges.
pub fn Edges::symmetric(horizontal : Double, vertical : Double) -> Edges {
  let h = sanitize_finite(horizontal)
  let v = sanitize_finite(vertical)
  { top: v, right: h, bottom: v, left: h }
}

///|
/// Top edge extent.
pub fn Edges::top(self : Edges) -> Double {
  self.top
}

///|
/// Right edge extent.
pub fn Edges::right(self : Edges) -> Double {
  self.right
}

///|
/// Bottom edge extent.
pub fn Edges::bottom(self : Edges) -> Double {
  self.bottom
}

///|
/// Left edge extent.
pub fn Edges::left(self : Edges) -> Double {
  self.left
}

///|
/// Total horizontal extent `left + right`, sanitized to finite.
pub fn Edges::horizontal(self : Edges) -> Double {
  sanitize_finite(self.left + self.right)
}

///|
/// Total vertical extent `top + bottom`, sanitized to finite.
pub fn Edges::vertical(self : Edges) -> Double {
  sanitize_finite(self.top + self.bottom)
}

///|
/// Returns `true` when all four sides are `0.0`.
pub fn Edges::is_zero(self : Edges) -> Bool {
  self.top == 0.0 && self.right == 0.0 && self.bottom == 0.0 && self.left == 0.0
}

///|
/// Clamps each side to `>= 0.0`.
pub fn Edges::clamp_non_negative(self : Edges) -> Edges {
  {
    top: sanitize_non_negative(self.top),
    right: sanitize_non_negative(self.right),
    bottom: sanitize_non_negative(self.bottom),
    left: sanitize_non_negative(self.left),
  }
}

///|
/// Component-wise addition of two `Edges`.
pub fn Edges::add(self : Edges, other : Edges) -> Edges {
  Edges::new(
    self.top + other.top,
    self.right + other.right,
    self.bottom + other.bottom,
    self.left + other.left,
  )
}

///|
pub impl Add for Edges with add(self : Edges, other : Edges) -> Edges {
  self.add(other)
}

///|
/// Component-wise maximum of two `Edges` (useful when combining multiple shadow
/// or stroke ink outsets).
pub fn Edges::max(self : Edges, other : Edges) -> Edges {
  Edges::new(
    self.top.max(other.top),
    self.right.max(other.right),
    self.bottom.max(other.bottom),
    self.left.max(other.left),
  )
}

///|
/// Straight-alpha RGBA color with channels normalized in `[0.0, 1.0]`.
#valtype
#derive(Eq, Hash, Debug)
pub struct Color {
  priv r : Double
  priv g : Double
  priv b : Double
  priv a : Double
}

///|
/// Constructs a color from normalized straight-alpha RGBA channels in
/// `[0.0, 1.0]`. Non-finite or out-of-range channels are clamped safely.
pub fn Color::from_rgba(
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Color {
  { r: clamp_unit(r), g: clamp_unit(g), b: clamp_unit(b), a: clamp_unit(a) }
}

///|
/// Constructs an opaque color from normalized RGB channels in `[0.0, 1.0]`.
pub fn Color::from_rgb(r : Double, g : Double, b : Double) -> Color {
  Color::from_rgba(r, g, b, 1.0)
}

///|
/// Constructs a color from 8-bit integer RGBA channels clamped to `[0, 255]`.
pub fn Color::from_rgba8(
  r : Int32,
  g : Int32,
  b : Int32,
  a : Int32,
) -> Color {
  let cr = r.clamp(min=0, max=255).to_double() / 255.0
  let cg = g.clamp(min=0, max=255).to_double() / 255.0
  let cb = b.clamp(min=0, max=255).to_double() / 255.0
  let ca = a.clamp(min=0, max=255).to_double() / 255.0
  Color::from_rgba(cr, cg, cb, ca)
}

///|
/// Constructs an opaque color from 8-bit integer RGB channels clamped to
/// `[0, 255]`.
pub fn Color::from_rgb8(r : Int32, g : Int32, b : Int32) -> Color {
  Color::from_rgba8(r, g, b, 255)
}

///|
/// Unpacks a `0xRRGGBBAA` 32-bit unsigned integer into a `Color`.
pub fn Color::from_u32_rgba(packed : UInt32) -> Color {
  let r = ((packed >> 24) & 0xFFU).reinterpret_as_int()
  let g = ((packed >> 16) & 0xFFU).reinterpret_as_int()
  let b = ((packed >> 8) & 0xFFU).reinterpret_as_int()
  let a = (packed & 0xFFU).reinterpret_as_int()
  Color::from_rgba8(r, g, b, a)
}

///|
/// Fully transparent color `(0, 0, 0, 0)`.
pub fn Color::transparent() -> Color {
  { r: 0.0, g: 0.0, b: 0.0, a: 0.0 }
}

///|
/// Opaque black `(0, 0, 0, 1)`.
pub fn Color::black() -> Color {
  { r: 0.0, g: 0.0, b: 0.0, a: 1.0 }
}

///|
/// Opaque white `(1, 1, 1, 1)`.
pub fn Color::white() -> Color {
  { r: 1.0, g: 1.0, b: 1.0, a: 1.0 }
}

///|
/// Red channel in `[0.0, 1.0]`.
pub fn Color::r(self : Color) -> Double {
  self.r
}

///|
/// Green channel in `[0.0, 1.0]`.
pub fn Color::g(self : Color) -> Double {
  self.g
}

///|
/// Blue channel in `[0.0, 1.0]`.
pub fn Color::b(self : Color) -> Double {
  self.b
}

///|
/// Alpha channel in `[0.0, 1.0]`.
pub fn Color::a(self : Color) -> Double {
  self.a
}

///|
/// Returns a copy of this color with its alpha replaced by `clamp_unit(alpha)`.
pub fn Color::with_alpha(self : Color, alpha : Double) -> Color {
  { r: self.r, g: self.g, b: self.b, a: clamp_unit(alpha) }
}

///|
/// Multiplies this color's alpha by `clamp_unit(factor)`.
pub fn Color::multiply_opacity(self : Color, factor : Double) -> Color {
  { r: self.r, g: self.g, b: self.b, a: clamp_unit(self.a * clamp_unit(factor)) }
}

///|
/// Returns `true` when the color is fully transparent (`a <= 0.0`).
pub fn Color::is_transparent(self : Color) -> Bool {
  self.a <= 0.0
}

///|
/// Returns `true` when the color is fully opaque (`a >= 1.0`).
pub fn Color::is_opaque(self : Color) -> Bool {
  self.a >= 1.0
}

///|
/// Quantizes straight-alpha channels to 8-bit integers `(r, g, b, a)` in
/// `[0, 255]`.
pub fn Color::to_rgba8(self : Color) -> (Int32, Int32, Int32, Int32) {
  (
    channel_to_u8(self.r),
    channel_to_u8(self.g),
    channel_to_u8(self.b),
    channel_to_u8(self.a),
  )
}

///|
/// Packs straight-alpha 8-bit channels into a `0xRRGGBBAA` `UInt32`.
pub fn Color::to_u32_rgba(self : Color) -> UInt32 {
  let (r, g, b, a) = self.to_rgba8()
  (r.reinterpret_as_uint() << 24) |
  (g.reinterpret_as_uint() << 16) |
  (b.reinterpret_as_uint() << 8) |
  a.reinterpret_as_uint()
}

///|
/// Converts straight-alpha channels to premultiplied `(r * a, g * a, b * a, a)`.
pub fn Color::to_premultiplied(
  self : Color,
) -> (Double, Double, Double, Double) {
  (
    clamp_unit(self.r * self.a),
    clamp_unit(self.g * self.a),
    clamp_unit(self.b * self.a),
    self.a,
  )
}

///|
/// Converts premultiplied RGBA channels back into a straight-alpha `Color`.
/// Zero or negative alpha returns `Color::transparent()` without dividing by
/// zero; RGB components exceeding alpha saturate cleanly to `1.0`.
pub fn Color::from_premultiplied(
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> Color {
  let alpha = clamp_unit(a)
  if alpha <= 0.0 {
    return Color::transparent()
  }
  let pr = clamp_unit(r)
  let pg = clamp_unit(g)
  let pb = clamp_unit(b)
  let sr = if pr >= alpha { 1.0 } else { pr / alpha }
  let sg = if pg >= alpha { 1.0 } else { pg / alpha }
  let sb = if pb >= alpha { 1.0 } else { pb / alpha }
  Color::from_rgba(sr, sg, sb, alpha)
}

///|
/// Quantizes premultiplied RGBA channels to 8-bit integers `(pr, pg, pb, a)` in
/// `[0, 255]`.
pub fn Color::to_premultiplied_rgba8(
  self : Color,
) -> (Int32, Int32, Int32, Int32) {
  let (pr, pg, pb, pa) = self.to_premultiplied()
  (
    channel_to_u8(pr),
    channel_to_u8(pg),
    channel_to_u8(pb),
    channel_to_u8(pa),
  )
}
