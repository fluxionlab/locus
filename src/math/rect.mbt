///|
/// Empty-safe axis-aligned 2D rectangle in logical pixels (`+X` right, `+Y`
/// down).
///
/// Any rectangle with `width <= 0.0`, `height <= 0.0`, or non-finite bounds
/// (including `x + width` / `y + height` overflow) is canonicalized to
/// `Rect::empty()` = `(0.0, 0.0, 0.0, 0.0)`.
#valtype
#derive(Eq, Hash, Debug)
pub struct Rect {
  priv x : Double
  priv y : Double
  priv width : Double
  priv height : Double
}

///|
/// Returns the canonical empty rectangle `(0.0, 0.0, 0.0, 0.0)`.
pub fn Rect::empty() -> Rect {
  { x: 0.0, y: 0.0, width: 0.0, height: 0.0 }
}

///|
/// Constructs a `Rect` from origin `(x, y)` and extent `(width, height)`.
/// Non-positive extent or non-finite bounds canonicalize to `Rect::empty()`.
pub fn Rect::new(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> Rect {
  if !x.is_finite() ||
    !y.is_finite() ||
    !width.is_finite() ||
    !height.is_finite() ||
    width <= 0.0 ||
    height <= 0.0 {
    return Rect::empty()
  }
  let sx = sanitize_finite(x)
  let sy = sanitize_finite(y)
  if !(sx + width).is_finite() || !(sy + height).is_finite() {
    return Rect::empty()
  }
  { x: sx, y: sy, width, height }
}

///|
/// Constructs a `Rect` from an `origin : Vec2` and `size : Size`.
pub fn Rect::from_origin_size(origin : Vec2, size : Size) -> Rect {
  Rect::new(origin.x(), origin.y(), size.width(), size.height())
}

///|
/// Constructs a `Rect` from absolute `(left, top, right, bottom)` edges.
/// Inverted, degenerate, or non-finite edges canonicalize to `Rect::empty()`.
pub fn Rect::from_ltrb(
  left : Double,
  top : Double,
  right : Double,
  bottom : Double,
) -> Rect {
  if !left.is_finite() ||
    !top.is_finite() ||
    !right.is_finite() ||
    !bottom.is_finite() {
    return Rect::empty()
  }
  let width = right - left
  let height = bottom - top
  if !width.is_finite() || !height.is_finite() || width <= 0.0 || height <= 0.0 {
    return Rect::empty()
  }
  let sx = sanitize_finite(left)
  let sy = sanitize_finite(top)
  if !(sx + width).is_finite() || !(sy + height).is_finite() {
    return Rect::empty()
  }
  { x: sx, y: sy, width, height }
}

///|
/// Constructs the bounding rectangle spanned by two corner points.
/// Degenerate (zero width or height) spans canonicalize to `Rect::empty()`.
pub fn Rect::from_points(a : Vec2, b : Vec2) -> Rect {
  Rect::from_ltrb(
    a.x().min(b.x()),
    a.y().min(b.y()),
    a.x().max(b.x()),
    a.y().max(b.y()),
  )
}

///|
/// Left X coordinate (`0.0` for `Rect::empty()`).
pub fn Rect::x(self : Rect) -> Double {
  self.x
}

///|
/// Top Y coordinate (`0.0` for `Rect::empty()`).
pub fn Rect::y(self : Rect) -> Double {
  self.y
}

///|
/// Width (`0.0` for `Rect::empty()`).
pub fn Rect::width(self : Rect) -> Double {
  self.width
}

///|
/// Height (`0.0` for `Rect::empty()`).
pub fn Rect::height(self : Rect) -> Double {
  self.height
}

///|
/// Returns `true` when this rectangle is empty.
pub fn Rect::is_empty(self : Rect) -> Bool {
  self.width <= 0.0 || self.height <= 0.0
}

///|
/// Left edge `x`.
pub fn Rect::min_x(self : Rect) -> Double {
  self.x
}

///|
/// Top edge `y`.
pub fn Rect::min_y(self : Rect) -> Double {
  self.y
}

///|
/// Right edge `x + width`.
pub fn Rect::max_x(self : Rect) -> Double {
  sanitize_finite(self.x + self.width)
}

///|
/// Bottom edge `y + height`.
pub fn Rect::max_y(self : Rect) -> Double {
  sanitize_finite(self.y + self.height)
}

///|
/// Top-left origin `(x, y)`.
pub fn Rect::origin(self : Rect) -> Vec2 {
  Vec2::new(self.x, self.y)
}

///|
/// Extent `(width, height)`.
pub fn Rect::size(self : Rect) -> Size {
  Size::new(self.width, self.height)
}

///|
/// Center point `(x + width / 2, y + height / 2)`.
pub fn Rect::center(self : Rect) -> Vec2 {
  Vec2::new(self.x + self.width * 0.5, self.y + self.height * 0.5)
}

///|
/// Surface area `width * height` (`0.0` when empty).
pub fn Rect::area(self : Rect) -> Double {
  if self.is_empty() {
    0.0
  } else {
    sanitize_non_negative(self.width * self.height)
  }
}

///|
/// Perimeter `2 * (width + height)` (`0.0` when empty).
pub fn Rect::perimeter(self : Rect) -> Double {
  if self.is_empty() {
    0.0
  } else {
    sanitize_non_negative(2.0 * (self.width + self.height))
  }
}

///|
/// Bounding union of two rectangles with `Rect::empty()` as strict identity
/// (never pulls non-empty negative-coordinate bounds toward `(0.0, 0.0)`).
pub fn Rect::union(self : Rect, other : Rect) -> Rect {
  if self.is_empty() {
    return other
  }
  if other.is_empty() {
    return self
  }
  Rect::from_ltrb(
    self.min_x().min(other.min_x()),
    self.min_y().min(other.min_y()),
    self.max_x().max(other.max_x()),
    self.max_y().max(other.max_y()),
  )
}

///|
/// Intersection of two rectangles under half-open semantics. Touching edges
/// produce `Rect::empty()`.
pub fn Rect::intersection(self : Rect, other : Rect) -> Rect {
  if self.is_empty() || other.is_empty() {
    return Rect::empty()
  }
  Rect::from_ltrb(
    self.min_x().max(other.min_x()),
    self.min_y().max(other.min_y()),
    self.max_x().min(other.max_x()),
    self.max_y().min(other.max_y()),
  )
}

///|
/// Returns `true` when `self` and `other` have non-empty interior overlap
/// (edge-touching rectangles do not intersect).
pub fn Rect::intersects(self : Rect, other : Rect) -> Bool {
  !self.is_empty() &&
  !other.is_empty() &&
  self.min_x() < other.max_x() &&
  self.max_x() > other.min_x() &&
  self.min_y() < other.max_y() &&
  self.max_y() > other.min_y()
}

///|
/// Half-open point containment `[x, x + width) x [y, y + height)`. Always
/// returns `false` for `Rect::empty()`.
pub fn Rect::contains_point(self : Rect, pt : Vec2) -> Bool {
  if self.is_empty() || !pt.is_finite() {
    return false
  }
  pt.x() >= self.min_x() &&
  pt.x() < self.max_x() &&
  pt.y() >= self.min_y() &&
  pt.y() < self.max_y()
}

///|
/// Returns `true` when `other` is completely enclosed within `self`. Returns
/// `false` if either rectangle is empty.
pub fn Rect::contains_rect(self : Rect, other : Rect) -> Bool {
  if self.is_empty() || other.is_empty() {
    return false
  }
  other.min_x() >= self.min_x() &&
  other.max_x() <= self.max_x() &&
  other.min_y() >= self.min_y() &&
  other.max_y() <= self.max_y()
}

///|
/// Translates this rectangle by `offset`, preserving `Rect::empty()`.
pub fn Rect::translate(self : Rect, offset : Vec2) -> Rect {
  if self.is_empty() {
    return Rect::empty()
  }
  Rect::new(self.x + offset.x(), self.y + offset.y(), self.width, self.height)
}

///|
/// Translates this rectangle by `(dx, dy)`, preserving `Rect::empty()`.
pub fn Rect::translate_xy(self : Rect, dx : Double, dy : Double) -> Rect {
  if self.is_empty() {
    return Rect::empty()
  }
  Rect::new(
    self.x + sanitize_finite(dx),
    self.y + sanitize_finite(dy),
    self.width,
    self.height,
  )
}

///|
/// Expands (or shrinks if negative) symmetrically by `dx` horizontally and `dy`
/// vertically, preserving `Rect::empty()`.
pub fn Rect::inflate(self : Rect, dx : Double, dy : Double) -> Rect {
  self.outset(Edges::symmetric(dx, dy))
}

///|
/// Expands each side outward by `edges`, preserving `Rect::empty()`.
pub fn Rect::outset(self : Rect, edges : Edges) -> Rect {
  if self.is_empty() {
    return Rect::empty()
  }
  Rect::from_ltrb(
    self.min_x() - edges.left(),
    self.min_y() - edges.top(),
    self.max_x() + edges.right(),
    self.max_y() + edges.bottom(),
  )
}

///|
/// Shrinks each side inward by `edges`, preserving `Rect::empty()`.
pub fn Rect::inset(self : Rect, edges : Edges) -> Rect {
  if self.is_empty() {
    return Rect::empty()
  }
  Rect::from_ltrb(
    self.min_x() + edges.left(),
    self.min_y() + edges.top(),
    self.max_x() - edges.right(),
    self.max_y() - edges.bottom(),
  )
}

///|
/// Aligns all four absolute edges independently to the physical pixel grid at
/// `scale_factor` (`round(edge * scale_factor) / scale_factor`) and derives
/// snapped `(width, height)` from the snapped edges so adjacent siblings share
/// identical edges without 1px cracks or overlap.
///
/// Empty rectangles stay empty; non-finite or non-positive `scale_factor`
/// returns `self` unchanged.
pub fn Rect::snap_to_pixel_grid(self : Rect, scale_factor : Double) -> Rect {
  if self.is_empty() {
    return Rect::empty()
  }
  if !scale_factor.is_finite() || scale_factor <= 0.0 {
    return self
  }
  let l = (self.min_x() * scale_factor).round() / scale_factor
  let t = (self.min_y() * scale_factor).round() / scale_factor
  let r = (self.max_x() * scale_factor).round() / scale_factor
  let b = (self.max_y() * scale_factor).round() / scale_factor
  if !l.is_finite() || !t.is_finite() || !r.is_finite() || !b.is_finite() {
    return self
  }
  Rect::from_ltrb(l, t, r, b)
}
