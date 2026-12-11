///|
/// Generational Arena handle for a node inside a `SceneGraph`.
#valtype
#derive(Eq, Hash, Debug)
pub struct SceneNodeId {
  priv index : Int32
  priv gen : Int32
}

///|
pub fn SceneNodeId::new(index : Int32, gen : Int32) -> SceneNodeId {
  { index, gen }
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
/// 2D vector / point in logical pixels (`+X` right, `+Y` down).
#valtype
#derive(Eq, Debug)
pub struct Vec2 {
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
/// Axis-aligned rectangle in logical pixels (`(x, y)` top-left origin).
#valtype
#derive(Eq, Debug)
pub struct Rect {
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
pub fn Rect::contains(self : Rect, p : Vec2) -> Bool {
  p.x >= self.x &&
  p.x <= self.x + self.width &&
  p.y >= self.y &&
  p.y <= self.y + self.height
}

///|
pub fn Rect::union(self : Rect, other : Rect) -> Rect {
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
pub struct Transform2D {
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
pub fn Transform2D::transform_point(self : Transform2D, p : Vec2) -> Vec2 {
  {
    x: self.a * p.x + self.c * p.y + self.tx,
    y: self.b * p.x + self.d * p.y + self.ty,
  }
}
