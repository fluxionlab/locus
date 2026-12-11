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
  { x: 0.0, y: 0.0, width: 0.0, height: 0.0, }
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
  { x: sx, y: sy, width, height, }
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
  { x: sx, y: sy, width, height, }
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

///|
fn sanitize_corner_radius(r : Vec2) -> Vec2 {
  let rx = sanitize_non_negative(r.x())
  let ry = sanitize_non_negative(r.y())
  if rx <= 0.0 || ry <= 0.0 {
    Vec2::zero()
  } else {
    Vec2::new(rx, ry)
  }
}

///|
fn sanitize_circular_radius(r : Double) -> Vec2 {
  let s = sanitize_non_negative(r)
  if s <= 0.0 {
    Vec2::zero()
  } else {
    Vec2::new(s, s)
  }
}

///|
fn edge_scale_ratio(extent : Double, a : Double, b : Double) -> Double {
  let sum = a + b
  if sum <= 0.0 {
    1.0
  } else if sum.is_finite() {
    extent / sum
  } else {
    extent * 0.5 / (a * 0.5 + b * 0.5)
  }
}

///|
fn inset_corner(corner : Vec2, h_edge : Double, v_edge : Double) -> Vec2 {
  if corner.is_zero() {
    Vec2::zero()
  } else {
    sanitize_corner_radius(Vec2::new(corner.x() - h_edge, corner.y() - v_edge))
  }
}

///|
fn outset_corner(corner : Vec2, h_edge : Double, v_edge : Double) -> Vec2 {
  if corner.is_zero() {
    Vec2::zero()
  } else {
    sanitize_corner_radius(Vec2::new(corner.x() + h_edge, corner.y() + v_edge))
  }
}

///|
/// Independent elliptical corner radii (`top_left`, `top_right`,
/// `bottom_right`, `bottom_left`) in logical pixels.
///
/// Each corner stores a non-negative finite `(rx, ry)` pair; if either axis is
/// non-positive or non-finite the corner canonicalizes to a sharp `(0.0, 0.0)`
/// corner.
#valtype
#derive(Eq, Hash, Debug)
pub struct CornerRadii {
  priv top_left : Vec2
  priv top_right : Vec2
  priv bottom_right : Vec2
  priv bottom_left : Vec2
}

///|
/// Returns zero (sharp) radii for all four corners.
pub fn CornerRadii::zero() -> CornerRadii {
  let z = Vec2::zero()
  { top_left: z, top_right: z, bottom_right: z, bottom_left: z, }
}

///|
/// Constructs uniform circular corner radii on all four corners.
pub fn CornerRadii::uniform(radius : Double) -> CornerRadii {
  let c = sanitize_circular_radius(radius)
  { top_left: c, top_right: c, bottom_right: c, bottom_left: c, }
}

///|
/// Constructs circular corner radii in CSS clockwise order
/// `(top_left, top_right, bottom_right, bottom_left)`.
pub fn CornerRadii::from_corners(
  top_left : Double,
  top_right : Double,
  bottom_right : Double,
  bottom_left : Double,
) -> CornerRadii {
  {
    top_left: sanitize_circular_radius(top_left),
    top_right: sanitize_circular_radius(top_right),
    bottom_right: sanitize_circular_radius(bottom_right),
    bottom_left: sanitize_circular_radius(bottom_left),
  }
}

///|
/// Constructs independent elliptical corner radii `(rx, ry)` in CSS clockwise
/// order `(top_left, top_right, bottom_right, bottom_left)`.
pub fn CornerRadii::from_elliptical(
  top_left : Vec2,
  top_right : Vec2,
  bottom_right : Vec2,
  bottom_left : Vec2,
) -> CornerRadii {
  {
    top_left: sanitize_corner_radius(top_left),
    top_right: sanitize_corner_radius(top_right),
    bottom_right: sanitize_corner_radius(bottom_right),
    bottom_left: sanitize_corner_radius(bottom_left),
  }
}

///|
/// Top-left elliptical corner radii `(rx, ry)`.
pub fn CornerRadii::top_left(self : CornerRadii) -> Vec2 {
  self.top_left
}

///|
/// Top-right elliptical corner radii `(rx, ry)`.
pub fn CornerRadii::top_right(self : CornerRadii) -> Vec2 {
  self.top_right
}

///|
/// Bottom-right elliptical corner radii `(rx, ry)`.
pub fn CornerRadii::bottom_right(self : CornerRadii) -> Vec2 {
  self.bottom_right
}

///|
/// Bottom-left elliptical corner radii `(rx, ry)`.
pub fn CornerRadii::bottom_left(self : CornerRadii) -> Vec2 {
  self.bottom_left
}

///|
/// Returns `true` when all four corners are sharp (`(0.0, 0.0)`).
pub fn CornerRadii::is_zero(self : CornerRadii) -> Bool {
  self.top_left.is_zero() &&
  self.top_right.is_zero() &&
  self.bottom_right.is_zero() &&
  self.bottom_left.is_zero()
}

///|
/// Scales all corner radii uniformly by `max(0.0, factor)`.
pub fn CornerRadii::scale(self : CornerRadii, factor : Double) -> CornerRadii {
  let f = sanitize_non_negative(factor)
  if f <= 0.0 {
    return CornerRadii::zero()
  }
  {
    top_left: sanitize_corner_radius(self.top_left.scale(f)),
    top_right: sanitize_corner_radius(self.top_right.scale(f)),
    bottom_right: sanitize_corner_radius(self.bottom_right.scale(f)),
    bottom_left: sanitize_corner_radius(self.bottom_left.scale(f)),
  }
}

///|
/// Axis-aligned rectangle paired with independent elliptical corner radii.
///
/// When `rect` is empty, `RoundedRect` canonicalizes to `RoundedRect::empty()`
/// (`is_empty() == true`, `effective_radii() == CornerRadii::zero()`).
#valtype
#derive(Eq, Hash, Debug)
pub struct RoundedRect {
  priv rect : Rect
  priv radii : CornerRadii
}

///|
/// Returns the canonical empty rounded rectangle.
pub fn RoundedRect::empty() -> RoundedRect {
  { rect: Rect::empty(), radii: CornerRadii::zero(), }
}

///|
/// Constructs a `RoundedRect` from `rect` and `radii`. Empty rectangles
/// canonicalize to `RoundedRect::empty()`.
pub fn RoundedRect::new(rect : Rect, radii : CornerRadii) -> RoundedRect {
  if rect.is_empty() {
    RoundedRect::empty()
  } else {
    { rect, radii, }
  }
}

///|
/// Constructs a sharp-cornered `RoundedRect` from `rect`.
pub fn RoundedRect::from_rect(rect : Rect) -> RoundedRect {
  RoundedRect::new(rect, CornerRadii::zero())
}

///|
/// Constructs a `RoundedRect` with a uniform circular corner `radius`.
pub fn RoundedRect::uniform(rect : Rect, radius : Double) -> RoundedRect {
  RoundedRect::new(rect, CornerRadii::uniform(radius))
}

///|
/// Outer bounding rectangle.
pub fn RoundedRect::rect(self : RoundedRect) -> Rect {
  self.rect
}

///|
/// Raw (unclamped) corner radii stored on this rounded rectangle.
pub fn RoundedRect::radii(self : RoundedRect) -> CornerRadii {
  self.radii
}

///|
/// Returns `true` when the underlying rectangle is empty.
pub fn RoundedRect::is_empty(self : RoundedRect) -> Bool {
  self.rect.is_empty()
}

///|
/// Returns `true` when all effective corner radii are zero (sharp rectangle).
pub fn RoundedRect::is_rect(self : RoundedRect) -> Bool {
  self.effective_radii().is_zero()
}

///|
/// Returns the CSS Backgrounds-3 §5.5 effective corner radii, proportionally
/// scaling all eight radius components by the minimum edge ratio `f <= 1.0`
/// whenever adjacent corner radii exceed their shared edge length.
///
/// Returns `CornerRadii::zero()` for empty rectangles.
pub fn RoundedRect::effective_radii(self : RoundedRect) -> CornerRadii {
  if self.rect.is_empty() || self.radii.is_zero() {
    return CornerRadii::zero()
  }
  let w = self.rect.width()
  let h = self.rect.height()
  let tl = self.radii.top_left
  let tr = self.radii.top_right
  let br = self.radii.bottom_right
  let bl = self.radii.bottom_left

  let mut f = 1.0
  let r_top = edge_scale_ratio(w, tl.x(), tr.x())
  if r_top < f {
    f = r_top
  }
  let r_bottom = edge_scale_ratio(w, bl.x(), br.x())
  if r_bottom < f {
    f = r_bottom
  }
  let r_left = edge_scale_ratio(h, tl.y(), bl.y())
  if r_left < f {
    f = r_left
  }
  let r_right = edge_scale_ratio(h, tr.y(), br.y())
  if r_right < f {
    f = r_right
  }

  if !f.is_finite() || f <= 0.0 {
    return CornerRadii::zero()
  }
  if f >= 1.0 {
    return self.radii
  }
  {
    top_left: sanitize_corner_radius(
      Vec2::new((tl.x() * f).min(w), (tl.y() * f).min(h)),
    ),
    top_right: sanitize_corner_radius(
      Vec2::new((tr.x() * f).min(w), (tr.y() * f).min(h)),
    ),
    bottom_right: sanitize_corner_radius(
      Vec2::new((br.x() * f).min(w), (br.y() * f).min(h)),
    ),
    bottom_left: sanitize_corner_radius(
      Vec2::new((bl.x() * f).min(w), (bl.y() * f).min(h)),
    ),
  }
}

///|
/// Exact geometric point containment using half-open outer `Rect` bounds
/// `[x, x + width) x [y, y + height)` refined by quarter-ellipse inequalities
/// at each rounded corner using `effective_radii()`.
pub fn RoundedRect::contains_point(self : RoundedRect, pt : Vec2) -> Bool {
  if !self.rect.contains_point(pt) {
    return false
  }
  let eff = self.effective_radii()
  if eff.is_zero() {
    return true
  }
  let x = pt.x()
  let y = pt.y()
  let l = self.rect.min_x()
  let t = self.rect.min_y()
  let r = self.rect.max_x()
  let b = self.rect.max_y()

  let tl = eff.top_left
  if tl.x() > 0.0 && tl.y() > 0.0 && x < l + tl.x() && y < t + tl.y() {
    let dx = (l + tl.x() - x) / tl.x()
    let dy = (t + tl.y() - y) / tl.y()
    if dx * dx + dy * dy > 1.0 {
      return false
    }
  }

  let tr = eff.top_right
  if tr.x() > 0.0 && tr.y() > 0.0 && x > r - tr.x() && y < t + tr.y() {
    let dx = (x - (r - tr.x())) / tr.x()
    let dy = (t + tr.y() - y) / tr.y()
    if dx * dx + dy * dy > 1.0 {
      return false
    }
  }

  let br = eff.bottom_right
  if br.x() > 0.0 && br.y() > 0.0 && x > r - br.x() && y > b - br.y() {
    let dx = (x - (r - br.x())) / br.x()
    let dy = (y - (b - br.y())) / br.y()
    if dx * dx + dy * dy > 1.0 {
      return false
    }
  }

  let bl = eff.bottom_left
  if bl.x() > 0.0 && bl.y() > 0.0 && x < l + bl.x() && y > b - bl.y() {
    let dx = (l + bl.x() - x) / bl.x()
    let dy = (y - (b - bl.y())) / bl.y()
    if dx * dx + dy * dy > 1.0 {
      return false
    }
  }

  true
}

///|
/// Translates this rounded rectangle by `offset`, preserving empty state.
pub fn RoundedRect::translate(self : RoundedRect, offset : Vec2) -> RoundedRect {
  if self.is_empty() {
    return RoundedRect::empty()
  }
  RoundedRect::new(self.rect.translate(offset), self.radii)
}

///|
/// Concentrically expands (or shrinks if negative) by `(dx, dy)` symmetrically.
pub fn RoundedRect::inflate(
  self : RoundedRect,
  dx : Double,
  dy : Double,
) -> RoundedRect {
  self.outset(Edges::symmetric(dx, dy))
}

///|
/// Concentrically expands each side outward by `edges` using
/// `effective_radii()` as the baseline. Sharp `(0.0, 0.0)` corners remain sharp
/// (matching CSS box-shadow spread semantics); empty rectangles remain empty.
pub fn RoundedRect::outset(self : RoundedRect, edges : Edges) -> RoundedRect {
  if self.is_empty() {
    return RoundedRect::empty()
  }
  let next_rect = self.rect.outset(edges)
  if next_rect.is_empty() {
    return RoundedRect::empty()
  }
  let eff = self.effective_radii()
  let next_radii : CornerRadii = {
    top_left: outset_corner(eff.top_left, edges.left(), edges.top()),
    top_right: outset_corner(eff.top_right, edges.right(), edges.top()),
    bottom_right: outset_corner(eff.bottom_right, edges.right(), edges.bottom()),
    bottom_left: outset_corner(eff.bottom_left, edges.left(), edges.bottom()),
  }
  RoundedRect::new(next_rect, next_radii)
}

///|
/// Concentrically shrinks each side inward by `edges` using
/// `effective_radii()` as the baseline, clamping corner radii at `0.0`. Empty
/// rectangles remain empty.
pub fn RoundedRect::inset(self : RoundedRect, edges : Edges) -> RoundedRect {
  if self.is_empty() {
    return RoundedRect::empty()
  }
  let next_rect = self.rect.inset(edges)
  if next_rect.is_empty() {
    return RoundedRect::empty()
  }
  let eff = self.effective_radii()
  let next_radii : CornerRadii = {
    top_left: inset_corner(eff.top_left, edges.left(), edges.top()),
    top_right: inset_corner(eff.top_right, edges.right(), edges.top()),
    bottom_right: inset_corner(eff.bottom_right, edges.right(), edges.bottom()),
    bottom_left: inset_corner(eff.bottom_left, edges.left(), edges.bottom()),
  }
  RoundedRect::new(next_rect, next_radii)
}
