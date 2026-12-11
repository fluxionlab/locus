///|
/// Generational Arena handle for a node inside a `SceneGraph`.
/// `gen == 0` is reserved for `SceneNodeId::none()`.
#valtype
#derive(Eq, Hash, Debug)
pub struct SceneNodeId {
  priv index : Int32
  priv gen : Int32
}

///|
pub fn SceneNodeId::none() -> SceneNodeId {
  { index: 0, gen: 0 }
}

///|
pub fn SceneNodeId::is_valid(self : SceneNodeId) -> Bool {
  self.gen > 0 && self.index >= 0
}

///|
pub fn SceneNodeId::index(self : SceneNodeId) -> Int32 {
  self.index
}

///|
pub fn SceneNodeId::gen(self : SceneNodeId) -> Int32 {
  self.gen
}

///|
/// Packs `(gen << 32) | index` into `UInt64` for lossless storage in
/// `@layout` `user_tag : UInt64` with full 32-bit ABA generation validation.
pub fn SceneNodeId::to_u64(self : SceneNodeId) -> UInt64 {
  let g = self.gen.reinterpret_as_uint().to_uint64()
  let idx = self.index.reinterpret_as_uint().to_uint64()
  (g << 32) | idx
}

///|
pub fn SceneNodeId::from_u64(packed : UInt64) -> SceneNodeId {
  let idx = (packed & 0xFFFF_FFFFUL).to_uint().reinterpret_as_int()
  let g = (packed >> 32).to_uint().reinterpret_as_int()
  if g <= 0 || idx < 0 {
    SceneNodeId::none()
  } else {
    { index: idx, gen: g }
  }
}

///|
/// 2D vector / point in logical pixels (`+X` right, `+Y` down).
#valtype
#derive(Eq, Debug)
pub(all) struct Vec2 {
  x : Double
  y : Double
}

///|
pub fn Vec2::new(x : Double, y : Double) -> Vec2 {
  { x, y }
}

///|
pub fn Vec2::zero() -> Vec2 {
  { x: 0.0, y: 0.0 }
}

///|
/// Four-sided scalar outset / inset distances in logical pixels.
#valtype
#derive(Eq, Debug)
pub(all) struct Edges {
  top : Double
  right : Double
  bottom : Double
  left : Double
}

///|
pub fn Edges::all(v : Double) -> Edges {
  { top: v, right: v, bottom: v, left: v }
}

///|
pub fn Edges::zero() -> Edges {
  Edges::all(0.0)
}

///|
/// Axis-aligned rectangle in logical pixels (`(x, y)` top-left origin).
/// Any rect with `width <= 0.0 || height <= 0.0` is treated as empty.
#valtype
#derive(Eq, Debug)
pub(all) struct Rect {
  x : Double
  y : Double
  width : Double
  height : Double
}

///|
pub fn Rect::new(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Rect {
  { x, y, width, height }
}

///|
pub fn Rect::zero() -> Rect {
  { x: 0.0, y: 0.0, width: 0.0, height: 0.0 }
}

///|
pub fn Rect::is_empty(self : Rect) -> Bool {
  !(self.width > 0.0 && self.height > 0.0)
}

///|
pub fn Rect::area(self : Rect) -> Double {
  if self.is_empty() {
    0.0
  } else {
    self.width * self.height
  }
}

///|
/// Half-open containment `[x, x + width) × [y, y + height)`; empty rects never
/// contain any point.
pub fn Rect::contains(self : Rect, p : Vec2) -> Bool {
  if self.is_empty() {
    return false
  }
  p.x >= self.x &&
  p.x < self.x + self.width &&
  p.y >= self.y &&
  p.y < self.y + self.height
}

///|
pub fn Rect::intersects(self : Rect, other : Rect) -> Bool {
  if self.is_empty() || other.is_empty() {
    return false
  }
  self.x < other.x + other.width &&
  self.x + self.width > other.x &&
  self.y < other.y + other.height &&
  self.y + self.height > other.y
}

///|
pub fn Rect::intersection(self : Rect, other : Rect) -> Rect {
  if !self.intersects(other) {
    return Rect::zero()
  }
  let x1 = if self.x > other.x { self.x } else { other.x }
  let y1 = if self.y > other.y { self.y } else { other.y }
  let r_self = self.x + self.width
  let r_other = other.x + other.width
  let x2 = if r_self < r_other { r_self } else { r_other }
  let b_self = self.y + self.height
  let b_other = other.y + other.height
  let y2 = if b_self < b_other { b_self } else { b_other }
  if x2 > x1 && y2 > y1 {
    { x: x1, y: y1, width: x2 - x1, height: y2 - y1 }
  } else {
    Rect::zero()
  }
}

///|
/// Empty-safe bounding union: empty rects act as the identity element and never
/// pull bounds toward `(0.0, 0.0)`.
pub fn Rect::union(self : Rect, other : Rect) -> Rect {
  if self.is_empty() {
    return other
  }
  if other.is_empty() {
    return self
  }
  let min_x = if self.x < other.x { self.x } else { other.x }
  let min_y = if self.y < other.y { self.y } else { other.y }
  let max_x_self = self.x + self.width
  let max_x_other = other.x + other.width
  let max_x = if max_x_self > max_x_other { max_x_self } else { max_x_other }
  let max_y_self = self.y + self.height
  let max_y_other = other.y + other.height
  let max_y = if max_y_self > max_y_other { max_y_self } else { max_y_other }
  { x: min_x, y: min_y, width: max_x - min_x, height: max_y - min_y }
}

///|
pub fn Rect::inflate(self : Rect, outset : Edges) -> Rect {
  if self.is_empty() {
    return Rect::zero()
  }
  let w = self.width + outset.left + outset.right
  let h = self.height + outset.top + outset.bottom
  if w <= 0.0 || h <= 0.0 {
    Rect::zero()
  } else {
    { x: self.x - outset.left, y: self.y - outset.top, width: w, height: h }
  }
}

///|
/// Per-corner border radii in logical pixels.
#valtype
#derive(Eq, Debug)
pub(all) struct CornerRadii {
  top_left : Double
  top_right : Double
  bottom_right : Double
  bottom_left : Double
}

///|
pub fn CornerRadii::uniform(r : Double) -> CornerRadii {
  let safe = if r > 0.0 { r } else { 0.0 }
  { top_left: safe, top_right: safe, bottom_right: safe, bottom_left: safe }
}

///|
pub fn CornerRadii::zero() -> CornerRadii {
  CornerRadii::uniform(0.0)
}

///|
#valtype
#derive(Eq, Debug)
pub(all) struct RoundedRect {
  rect : Rect
  radii : CornerRadii
}

///|
pub fn RoundedRect::new(rect : Rect, radii : CornerRadii) -> RoundedRect {
  { rect, radii }
}

///|
pub fn RoundedRect::contains(self : RoundedRect, p : Vec2) -> Bool {
  if !self.rect.contains(p) {
    return false
  }
  let max_r = (if self.rect.width < self.rect.height {
      self.rect.width
    } else {
      self.rect.height
    }) *
    0.5
  let clamp_r = (r : Double) => {
    if !(r > 0.0) {
      0.0
    } else if r > max_r {
      max_r
    } else {
      r
    }
  }
  let tl = clamp_r(self.radii.top_left)
  if tl > 0.0 && p.x < self.rect.x + tl && p.y < self.rect.y + tl {
    let dx = p.x - (self.rect.x + tl)
    let dy = p.y - (self.rect.y + tl)
    return dx * dx + dy * dy <= tl * tl
  }
  let tr = clamp_r(self.radii.top_right)
  let right = self.rect.x + self.rect.width
  if tr > 0.0 && p.x >= right - tr && p.y < self.rect.y + tr {
    let dx = p.x - (right - tr)
    let dy = p.y - (self.rect.y + tr)
    return dx * dx + dy * dy <= tr * tr
  }
  let br = clamp_r(self.radii.bottom_right)
  let bottom = self.rect.y + self.rect.height
  if br > 0.0 && p.x >= right - br && p.y >= bottom - br {
    let dx = p.x - (right - br)
    let dy = p.y - (bottom - br)
    return dx * dx + dy * dy <= br * br
  }
  let bl = clamp_r(self.radii.bottom_left)
  if bl > 0.0 && p.x < self.rect.x + bl && p.y >= bottom - bl {
    let dx = p.x - (self.rect.x + bl)
    let dy = p.y - (bottom - bl)
    return dx * dx + dy * dy <= bl * bl
  }
  true
}

///|
/// Compact `#valtype` RGBA8 color (`0xRRGGBBAA`).
#valtype
#derive(Eq, Hash, Debug)
pub struct Color {
  rgba : UInt
}

///|
pub fn Color::from_rgba8(r : Byte, g : Byte, b : Byte, a : Byte) -> Color {
  let rgba = (r.to_uint() << 24) |
    (g.to_uint() << 16) |
    (b.to_uint() << 8) |
    a.to_uint()
  { rgba, }
}

///|
pub fn Color::transparent() -> Color {
  { rgba: 0 }
}

///|
/// 2D affine transform `[a, b, c, d, tx, ty]` mapping `(x, y)` to
/// `(a * x + c * y + tx, b * x + d * y + ty)`.
#valtype
#derive(Eq, Debug)
pub(all) struct Transform2D {
  a : Double
  b : Double
  c : Double
  d : Double
  tx : Double
  ty : Double
}

///|
pub fn Transform2D::identity() -> Transform2D {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, tx: 0.0, ty: 0.0 }
}

///|
pub fn Transform2D::translate(tx : Double, ty : Double) -> Transform2D {
  { a: 1.0, b: 0.0, c: 0.0, d: 1.0, tx, ty }
}

///|
pub fn Transform2D::scale(sx : Double, sy : Double) -> Transform2D {
  { a: sx, b: 0.0, c: 0.0, d: sy, tx: 0.0, ty: 0.0 }
}

///|
pub fn Transform2D::mul(self : Transform2D, rhs : Transform2D) -> Transform2D {
  {
    a: self.a * rhs.a + self.c * rhs.b,
    b: self.b * rhs.a + self.d * rhs.b,
    c: self.a * rhs.c + self.c * rhs.d,
    d: self.b * rhs.c + self.d * rhs.d,
    tx: self.a * rhs.tx + self.c * rhs.ty + self.tx,
    ty: self.b * rhs.tx + self.d * rhs.ty + self.ty,
  }
}

///|
/// Invertible check returning `None` when the matrix is singular (e.g.
/// `scale(0.0, 0.0)` collapse animation), preventing `NaN`/`Infinity` hit-test
/// corruption.
pub fn Transform2D::inverse(self : Transform2D) -> Transform2D? {
  let det = self.a * self.d - self.b * self.c
  if det.is_nan() || det.abs() <= 1.0e-12 {
    return None
  }
  let inv_det = 1.0 / det
  let ia = self.d * inv_det
  let ib = -self.b * inv_det
  let ic = -self.c * inv_det
  let id = self.a * inv_det
  Some({
    a: ia,
    b: ib,
    c: ic,
    d: id,
    tx: -(ia * self.tx + ic * self.ty),
    ty: -(ib * self.tx + id * self.ty),
  })
}

///|
pub fn Transform2D::transform_point(self : Transform2D, p : Vec2) -> Vec2 {
  {
    x: self.a * p.x + self.c * p.y + self.tx,
    y: self.b * p.x + self.d * p.y + self.ty,
  }
}

///|
pub fn Transform2D::transform_rect_aabb(self : Transform2D, r : Rect) -> Rect {
  if r.is_empty() {
    return Rect::zero()
  }
  let p0 = self.transform_point(Vec2::new(r.x, r.y))
  let p1 = self.transform_point(Vec2::new(r.x + r.width, r.y))
  let p2 = self.transform_point(Vec2::new(r.x, r.y + r.height))
  let p3 = self.transform_point(Vec2::new(r.x + r.width, r.y + r.height))
  let min2 = (u : Double, v : Double) => if u < v { u } else { v }
  let max2 = (u : Double, v : Double) => if u > v { u } else { v }
  let min_x = min2(min2(p0.x, p1.x), min2(p2.x, p3.x))
  let min_y = min2(min2(p0.y, p1.y), min2(p2.y, p3.y))
  let max_x = max2(max2(p0.x, p1.x), max2(p2.x, p3.x))
  let max_y = max2(max2(p0.y, p1.y), max2(p2.y, p3.y))
  Rect::new(min_x, min_y, max_x - min_x, max_y - min_y)
}
