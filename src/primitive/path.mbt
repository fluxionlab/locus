///|
const DEFAULT_FLATTEN_TOLERANCE : Double = 0.25

///|
const MIN_FLATTEN_TOLERANCE : Double = 1.0e-4

///|
const MAX_SUBDIVISION_DEPTH : Int32 = 16

///|
const CIRCLE_KAPPA : Double = 0.5522847498307936

///|
const EXTREMA_EPS_SCALE : Double = 1.0e-12

///|
const DEDUP_EPS_SCALE : Double = 1.0e-12

///|
const LARGE_COORD_REL_TOL : Double = 1.0e-9

///|
/// Elementary 2D vector path command in local logical coordinates.
#derive(Eq, Hash, Debug)
pub(all) enum PathCommand {
  MoveTo(@math.Vec2)
  LineTo(@math.Vec2)
  QuadTo(@math.Vec2, @math.Vec2)
  CubicTo(@math.Vec2, @math.Vec2, @math.Vec2)
  Close
}

///|
/// Polygon fill winding rule for interior containment tests.
#derive(Eq, Hash, Debug)
pub(all) enum FillRule {
  NonZero
  EvenOdd
}

///|
/// Flattened polyline representation of a single subpath produced by adaptive
/// De Casteljau subdivision.
#derive(Eq, Hash, Debug)
pub struct FlattenedSubpath {
  priv points : Array[@math.Vec2]
  priv closed : Bool
}

///|
/// Returns a defensive copy of the subpath's vertices.
pub fn FlattenedSubpath::points(self : FlattenedSubpath) -> Array[@math.Vec2] {
  self.points.copy()
}

///|
/// Returns `true` if this subpath was explicitly terminated by `PathCommand::Close`.
pub fn FlattenedSubpath::is_closed(self : FlattenedSubpath) -> Bool {
  self.closed
}

///|
/// Number of vertices in this flattened subpath.
pub fn FlattenedSubpath::point_count(self : FlattenedSubpath) -> Int32 {
  self.points.length()
}

///|
/// Immutable 2D vector path with fill rule, analytic curve bounds, adaptive
/// De Casteljau flattening, and exact geometric fill/stroke hit-testing.
#derive(Eq, Hash, Debug)
pub struct VectorPath {
  priv commands : Array[PathCommand]
  priv fill_rule : FillRule
}

///|
/// Mutable builder for constructing `VectorPath` instances.
pub struct VectorPathBuilder {
  priv commands : Array[PathCommand]
  priv mut fill_rule : FillRule
}

///|
/// Creates a new empty `VectorPathBuilder`.
pub fn VectorPathBuilder::new(
  fill_rule? : FillRule = FillRule::NonZero,
) -> VectorPathBuilder {
  { commands: [], fill_rule }
}

///|
/// Sets the fill rule used by the built path.
pub fn VectorPathBuilder::set_fill_rule(
  self : VectorPathBuilder,
  fill_rule : FillRule,
) -> Unit {
  self.fill_rule = fill_rule
}

///|
/// Starts a new subpath at `pt`.
pub fn VectorPathBuilder::move_to(
  self : VectorPathBuilder,
  pt : @math.Vec2,
) -> Unit {
  self.commands.push(PathCommand::MoveTo(pt))
}

///|
/// Appends a straight line segment to `pt`.
pub fn VectorPathBuilder::line_to(
  self : VectorPathBuilder,
  pt : @math.Vec2,
) -> Unit {
  self.commands.push(PathCommand::LineTo(pt))
}

///|
/// Appends a quadratic Bezier segment with control point `ctrl` and endpoint `to`.
pub fn VectorPathBuilder::quad_to(
  self : VectorPathBuilder,
  ctrl : @math.Vec2,
  to : @math.Vec2,
) -> Unit {
  self.commands.push(PathCommand::QuadTo(ctrl, to))
}

///|
/// Appends a cubic Bezier segment with control points `ctrl1`, `ctrl2` and
/// endpoint `to`.
pub fn VectorPathBuilder::cubic_to(
  self : VectorPathBuilder,
  ctrl1 : @math.Vec2,
  ctrl2 : @math.Vec2,
  to : @math.Vec2,
) -> Unit {
  self.commands.push(PathCommand::CubicTo(ctrl1, ctrl2, to))
}

///|
/// Closes the current subpath.
pub fn VectorPathBuilder::close(self : VectorPathBuilder) -> Unit {
  self.commands.push(PathCommand::Close)
}

///|
/// Appends a clockwise axis-aligned rectangle subpath. No-op for empty rects.
pub fn VectorPathBuilder::add_rect(
  self : VectorPathBuilder,
  rect : @math.Rect,
) -> Unit {
  if rect.is_empty() {
    return
  }
  let x0 = rect.min_x()
  let y0 = rect.min_y()
  let x1 = rect.max_x()
  let y1 = rect.max_y()
  self.move_to(@math.Vec2::new(x0, y0))
  self.line_to(@math.Vec2::new(x1, y0))
  self.line_to(@math.Vec2::new(x1, y1))
  self.line_to(@math.Vec2::new(x0, y1))
  self.close()
}

///|
/// Appends a clockwise rounded-rectangle subpath. No-op for empty rounded rects.
pub fn VectorPathBuilder::add_rounded_rect(
  self : VectorPathBuilder,
  rrect : @math.RoundedRect,
) -> Unit {
  if rrect.is_empty() {
    return
  }
  let rect = rrect.rect()
  if rrect.is_rect() {
    self.add_rect(rect)
    return
  }
  let radii = rrect.effective_radii()
  let x0 = rect.min_x()
  let y0 = rect.min_y()
  let x1 = rect.max_x()
  let y1 = rect.max_y()
  let tl = radii.top_left()
  let tr = radii.top_right()
  let br = radii.bottom_right()
  let bl = radii.bottom_left()
  let tlx = tl.x()
  let tly = tl.y()
  let trx = tr.x()
  let try_ = tr.y()
  let brx = br.x()
  let bry = br.y()
  let blx = bl.x()
  let bly = bl.y()

  self.move_to(@math.Vec2::new(x0 + tlx, y0))
  if x1 - trx > x0 + tlx {
    self.line_to(@math.Vec2::new(x1 - trx, y0))
  }
  if trx > 0.0 && try_ > 0.0 {
    self.cubic_to(
      @math.Vec2::new(x1 - trx + trx * CIRCLE_KAPPA, y0),
      @math.Vec2::new(x1, y0 + try_ - try_ * CIRCLE_KAPPA),
      @math.Vec2::new(x1, y0 + try_),
    )
  }
  if y1 - bry > y0 + try_ {
    self.line_to(@math.Vec2::new(x1, y1 - bry))
  }
  if brx > 0.0 && bry > 0.0 {
    self.cubic_to(
      @math.Vec2::new(x1, y1 - bry + bry * CIRCLE_KAPPA),
      @math.Vec2::new(x1 - brx + brx * CIRCLE_KAPPA, y1),
      @math.Vec2::new(x1 - brx, y1),
    )
  }
  if x0 + blx < x1 - brx {
    self.line_to(@math.Vec2::new(x0 + blx, y1))
  }
  if blx > 0.0 && bly > 0.0 {
    self.cubic_to(
      @math.Vec2::new(x0 + blx - blx * CIRCLE_KAPPA, y1),
      @math.Vec2::new(x0, y1 - bly + bly * CIRCLE_KAPPA),
      @math.Vec2::new(x0, y1 - bly),
    )
  }
  if y0 + tly < y1 - bly {
    self.line_to(@math.Vec2::new(x0, y0 + tly))
  }
  if tlx > 0.0 && tly > 0.0 {
    self.cubic_to(
      @math.Vec2::new(x0, y0 + tly - tly * CIRCLE_KAPPA),
      @math.Vec2::new(x0 + tlx - tlx * CIRCLE_KAPPA, y0),
      @math.Vec2::new(x0 + tlx, y0),
    )
  }
  self.close()
}

///|
/// Appends a clockwise circle approximated by 4 cubic Bezier arcs. No-op when
/// `radius` is non-positive or non-finite.
pub fn VectorPathBuilder::add_circle(
  self : VectorPathBuilder,
  center : @math.Vec2,
  radius : Double,
) -> Unit {
  let r = sanitize_non_negative(radius)
  if r <= 0.0 {
    return
  }
  let cx = center.x()
  let cy = center.y()
  let k = r * CIRCLE_KAPPA
  self.move_to(@math.Vec2::new(cx + r, cy))
  self.cubic_to(
    @math.Vec2::new(cx + r, cy + k),
    @math.Vec2::new(cx + k, cy + r),
    @math.Vec2::new(cx, cy + r),
  )
  self.cubic_to(
    @math.Vec2::new(cx - k, cy + r),
    @math.Vec2::new(cx - r, cy + k),
    @math.Vec2::new(cx - r, cy),
  )
  self.cubic_to(
    @math.Vec2::new(cx - r, cy - k),
    @math.Vec2::new(cx - k, cy - r),
    @math.Vec2::new(cx, cy - r),
  )
  self.cubic_to(
    @math.Vec2::new(cx + k, cy - r),
    @math.Vec2::new(cx + r, cy - k),
    @math.Vec2::new(cx + r, cy),
  )
  self.close()
}

///|
/// Finalizes and returns an immutable `VectorPath` owning a defensive copy of
/// the accumulated commands.
pub fn VectorPathBuilder::build(self : VectorPathBuilder) -> VectorPath {
  { commands: self.commands.copy(), fill_rule: self.fill_rule }
}

///|
/// Returns an empty `VectorPath`.
pub fn VectorPath::empty(fill_rule? : FillRule = FillRule::NonZero) -> VectorPath {
  { commands: [], fill_rule }
}

///|
/// Constructs a `VectorPath` from a command array (defensively copied).
pub fn VectorPath::new(
  commands : Array[PathCommand],
  fill_rule? : FillRule = FillRule::NonZero,
) -> VectorPath {
  { commands: commands.copy(), fill_rule }
}

///|
/// Convenience factory building a clockwise rectangular `VectorPath`.
pub fn VectorPath::from_rect(
  rect : @math.Rect,
  fill_rule? : FillRule = FillRule::NonZero,
) -> VectorPath {
  let b = VectorPathBuilder::new(fill_rule~)
  b.add_rect(rect)
  b.build()
}

///|
/// Convenience factory building a clockwise rounded-rectangle `VectorPath`.
pub fn VectorPath::from_rounded_rect(
  rrect : @math.RoundedRect,
  fill_rule? : FillRule = FillRule::NonZero,
) -> VectorPath {
  let b = VectorPathBuilder::new(fill_rule~)
  b.add_rounded_rect(rrect)
  b.build()
}

///|
/// Convenience factory building a clockwise circular `VectorPath`.
pub fn VectorPath::from_circle(
  center : @math.Vec2,
  radius : Double,
  fill_rule? : FillRule = FillRule::NonZero,
) -> VectorPath {
  let b = VectorPathBuilder::new(fill_rule~)
  b.add_circle(center, radius)
  b.build()
}

///|
/// Returns a defensive copy of this path's commands.
pub fn VectorPath::commands(self : VectorPath) -> Array[PathCommand] {
  self.commands.copy()
}

///|
/// Number of path commands.
pub fn VectorPath::command_count(self : VectorPath) -> Int32 {
  self.commands.length()
}

///|
/// Returns `true` when this path contains no commands.
pub fn VectorPath::is_empty(self : VectorPath) -> Bool {
  self.commands.length() == 0
}

///|
/// Fill winding rule of this path.
pub fn VectorPath::fill_rule(self : VectorPath) -> FillRule {
  self.fill_rule
}

///|
/// Returns a copy of this path with a different `FillRule`.
pub fn VectorPath::with_fill_rule(
  self : VectorPath,
  fill_rule : FillRule,
) -> VectorPath {
  { commands: self.commands.copy(), fill_rule }
}

///|
/// Returns `true` if this path contains at least one explicitly closed subpath.
pub fn VectorPath::has_closed_subpath(self : VectorPath) -> Bool {
  let mut has_subpath = false
  for i = 0; i < self.commands.length(); i = i + 1 {
    match self.commands[i] {
      PathCommand::MoveTo(_)
      | PathCommand::LineTo(_)
      | PathCommand::QuadTo(_, _)
      | PathCommand::CubicTo(_, _, _) => has_subpath = true
      PathCommand::Close => if has_subpath { return true }
    }
  }
  false
}

///|
fn sanitize_tolerance(tolerance : Double) -> Double {
  if !tolerance.is_finite() || tolerance <= 0.0 {
    DEFAULT_FLATTEN_TOLERANCE
  } else if tolerance < MIN_FLATTEN_TOLERANCE {
    MIN_FLATTEN_TOLERANCE
  } else {
    tolerance
  }
}

///|
fn midpoint(a : @math.Vec2, b : @math.Vec2) -> @math.Vec2 {
  @math.Vec2::new(
    a.x() + 0.5 * (b.x() - a.x()),
    a.y() + 0.5 * (b.y() - a.y()),
  )
}

///|
fn max_abs_pt(acc : Double, pt : @math.Vec2) -> Double {
  acc.max(pt.x().abs()).max(pt.y().abs())
}

///|
fn flatten_quad_rec(
  p0 : @math.Vec2,
  p1 : @math.Vec2,
  p2 : @math.Vec2,
  tol_limit_sq : Double,
  depth : Int32,
  out : Array[@math.Vec2],
) -> Unit {
  // Exact max chord deviation for quadratic Bezier is |p0 - 2*p1 + p2| / 4.
  // Computed in shifted difference form to avoid cancellation at large coords.
  let dx = p0.x() - p1.x() + (p2.x() - p1.x())
  let dy = p0.y() - p1.y() + (p2.y() - p1.y())
  let err_sq = dx * dx + dy * dy
  if depth >= MAX_SUBDIVISION_DEPTH ||
    (err_sq.is_finite() && err_sq <= tol_limit_sq) {
    out.push(p2)
    return
  }
  let p01 = midpoint(p0, p1)
  let p12 = midpoint(p1, p2)
  let p012 = midpoint(p01, p12)
  flatten_quad_rec(p0, p01, p012, tol_limit_sq, depth + 1, out)
  flatten_quad_rec(p012, p12, p2, tol_limit_sq, depth + 1, out)
}

///|
fn flatten_cubic_rec(
  p0 : @math.Vec2,
  p1 : @math.Vec2,
  p2 : @math.Vec2,
  p3 : @math.Vec2,
  tol_limit_sq : Double,
  depth : Int32,
  out : Array[@math.Vec2],
) -> Unit {
  // Tight chord deviation upper bound for cubic Bezier:
  // max(|3*p1 - 2*p0 - p3|, |3*p2 - p0 - 2*p3|) / 4 <= eff_tol.
  // Computed in shifted difference form to avoid cancellation at large coords.
  let ux = 3.0 * (p1.x() - p0.x()) - (p3.x() - p0.x())
  let uy = 3.0 * (p1.y() - p0.y()) - (p3.y() - p0.y())
  let vx = 3.0 * (p2.x() - p3.x()) - (p0.x() - p3.x())
  let vy = 3.0 * (p2.y() - p3.y()) - (p0.y() - p3.y())
  let u_sq = ux * ux + uy * uy
  let v_sq = vx * vx + vy * vy
  let err_sq = if u_sq > v_sq { u_sq } else { v_sq }
  if depth >= MAX_SUBDIVISION_DEPTH ||
    (err_sq.is_finite() && err_sq <= tol_limit_sq) {
    out.push(p3)
    return
  }
  let p01 = midpoint(p0, p1)
  let p12 = midpoint(p1, p2)
  let p23 = midpoint(p2, p3)
  let p012 = midpoint(p01, p12)
  let p123 = midpoint(p12, p23)
  let p0123 = midpoint(p012, p123)
  flatten_cubic_rec(p0, p01, p012, p0123, tol_limit_sq, depth + 1, out)
  flatten_cubic_rec(p0123, p123, p23, p3, tol_limit_sq, depth + 1, out)
}

///|
/// Flattens all curved segments into polylines using adaptive De Casteljau
/// subdivision with flatness tolerance `tolerance` (default `0.25` logical px)
/// and maximum recursion depth protection.
pub fn VectorPath::flatten(
  self : VectorPath,
  tolerance? : Double = DEFAULT_FLATTEN_TOLERANCE,
) -> Array[FlattenedSubpath] {
  let tol = sanitize_tolerance(tolerance)
  let subpaths : Array[FlattenedSubpath] = []
  let mut pts : Array[@math.Vec2] = []
  let mut has_subpath = false
  let mut has_cursor = false
  let mut current = @math.Vec2::zero()
  let mut subpath_start = @math.Vec2::zero()

  for i = 0; i < self.commands.length(); i = i + 1 {
    match self.commands[i] {
      PathCommand::MoveTo(p) => {
        if has_subpath {
          subpaths.push({ points: pts, closed: false })
        }
        pts = [p]
        current = p
        subpath_start = p
        has_subpath = true
        has_cursor = true
      }
      PathCommand::LineTo(p) => {
        if !has_subpath {
          if has_cursor {
            pts = [current, p]
            subpath_start = current
            current = p
            has_subpath = true
          } else {
            pts = [p]
            subpath_start = p
            current = p
            has_subpath = true
            has_cursor = true
          }
        } else {
          pts.push(p)
          current = p
        }
      }
      PathCommand::QuadTo(c, p) => {
        if !has_subpath {
          let start = if has_cursor { current } else { @math.Vec2::zero() }
          pts = [start]
          subpath_start = start
          current = start
          has_subpath = true
          has_cursor = true
        }
        let scale = max_abs_pt(max_abs_pt(max_abs_pt(1.0, current), c), p)
        let eff_tol = tol.max(scale * LARGE_COORD_REL_TOL)
        let limit = 4.0 * eff_tol
        let tol_limit_sq = limit * limit
        flatten_quad_rec(current, c, p, tol_limit_sq, 0, pts)
        current = p
      }
      PathCommand::CubicTo(c1, c2, p) => {
        if !has_subpath {
          let start = if has_cursor { current } else { @math.Vec2::zero() }
          pts = [start]
          subpath_start = start
          current = start
          has_subpath = true
          has_cursor = true
        }
        let scale = max_abs_pt(
          max_abs_pt(max_abs_pt(max_abs_pt(1.0, current), c1), c2),
          p,
        )
        let eff_tol = tol.max(scale * LARGE_COORD_REL_TOL)
        let limit = 4.0 * eff_tol
        let tol_limit_sq = limit * limit
        flatten_cubic_rec(current, c1, c2, p, tol_limit_sq, 0, pts)
        current = p
      }
      PathCommand::Close =>
        if has_subpath {
          subpaths.push({ points: pts, closed: true })
          pts = []
          current = subpath_start
          has_subpath = false
        }
    }
  }
  if has_subpath {
    subpaths.push({ points: pts, closed: false })
  }
  subpaths
}

///|
priv struct Extents {
  mut has_point : Bool
  mut min_x : Double
  mut min_y : Double
  mut max_x : Double
  mut max_y : Double
}

///|
fn Extents::new() -> Extents {
  { has_point: false, min_x: 0.0, min_y: 0.0, max_x: 0.0, max_y: 0.0 }
}

///|
fn Extents::include_xy(self : Extents, x : Double, y : Double) -> Unit {
  if !x.is_finite() || !y.is_finite() {
    return
  }
  if !self.has_point {
    self.has_point = true
    self.min_x = x
    self.min_y = y
    self.max_x = x
    self.max_y = y
  } else {
    if x < self.min_x {
      self.min_x = x
    }
    if x > self.max_x {
      self.max_x = x
    }
    if y < self.min_y {
      self.min_y = y
    }
    if y > self.max_y {
      self.max_y = y
    }
  }
}

///|
fn Extents::include_point(self : Extents, pt : @math.Vec2) -> Unit {
  self.include_xy(pt.x(), pt.y())
}

///|
fn Extents::include_box(
  self : Extents,
  min_x : Double,
  min_y : Double,
  max_x : Double,
  max_y : Double,
) -> Unit {
  self.include_xy(min_x, min_y)
  self.include_xy(max_x, max_y)
}

///|
fn Extents::to_rect(self : Extents) -> @math.Rect {
  if !self.has_point {
    @math.Rect::empty()
  } else {
    @math.Rect::from_ltrb(self.min_x, self.min_y, self.max_x, self.max_y)
  }
}

///|
fn eval_quad_1d(p0 : Double, d1 : Double, d2 : Double, t : Double) -> Double {
  p0 + t * (2.0 * (1.0 - t) * d1 + t * d2)
}

///|
fn quad_extrema_1d(
  p0 : Double,
  p1 : Double,
  p2 : Double,
) -> (Double, Double) {
  let mut lo = p0.min(p2)
  let mut hi = p0.max(p2)
  let d1 = p1 - p0
  let d2 = p2 - p0
  let denom = d2 - 2.0 * d1 // p0 - 2*p1 + p2
  let scale = 1.0.max(p0.abs()).max(p1.abs()).max(p2.abs())
  if denom.abs() > EXTREMA_EPS_SCALE * scale {
    let t = -d1 / denom
    if t > 0.0 && t < 1.0 {
      let val = eval_quad_1d(p0, d1, d2, t)
      if val < lo {
        lo = val
      }
      if val > hi {
        hi = val
      }
    }
  }
  (lo, hi)
}

///|
fn eval_cubic_1d(
  p0 : Double,
  d1 : Double,
  d2 : Double,
  d3 : Double,
  t : Double,
) -> Double {
  let u = 1.0 - t
  p0 + t * (3.0 * u * u * d1 + 3.0 * u * t * d2 + t * t * d3)
}

///|
fn cubic_extrema_1d(
  p0 : Double,
  p1 : Double,
  p2 : Double,
  p3 : Double,
) -> (Double, Double) {
  let mut lo = p0.min(p3)
  let mut hi = p0.max(p3)
  let d1 = p1 - p0
  let d2 = p2 - p0
  let d3 = p3 - p0
  // B'(t)/3 = a*t^2 + 2*b*t + c = 0
  let a = d3 - 3.0 * d2 + 3.0 * d1 // -p0 + 3*p1 - 3*p2 + p3
  let b = d2 - 2.0 * d1 // p0 - 2*p1 + p2
  let c = d1 // p1 - p0
  let scale = 1.0.max(p0.abs()).max(p1.abs()).max(p2.abs()).max(p3.abs())
  let eps = EXTREMA_EPS_SCALE * scale

  if a.abs() <= eps {
    if b.abs() > eps {
      let t = -c / (2.0 * b)
      if t > 0.0 && t < 1.0 {
        let val = eval_cubic_1d(p0, d1, d2, d3, t)
        if val < lo {
          lo = val
        }
        if val > hi {
          hi = val
        }
      }
    }
  } else {
    let disc = b * b - a * c
    if disc >= 0.0 {
      let sqrt_disc = disc.sqrt()
      let q = if b >= 0.0 { -(b + sqrt_disc) } else { -(b - sqrt_disc) }
      let t1 = q / a
      if t1 > 0.0 && t1 < 1.0 {
        let val = eval_cubic_1d(p0, d1, d2, d3, t1)
        if val < lo {
          lo = val
        }
        if val > hi {
          hi = val
        }
      }
      if q != 0.0 {
        let t2 = c / q
        if t2 > 0.0 && t2 < 1.0 {
          let val = eval_cubic_1d(p0, d1, d2, d3, t2)
          if val < lo {
            lo = val
          }
          if val > hi {
            hi = val
          }
        }
      }
    }
  }
  (lo, hi)
}

///|
fn VectorPath::raw_extents_and_curves(
  self : VectorPath,
) -> ((Double, Double, Double, Double)?, Bool) {
  let ext = Extents::new()
  let mut has_curves = false
  let mut has_subpath = false
  let mut has_cursor = false
  let mut current = @math.Vec2::zero()
  let mut subpath_start = @math.Vec2::zero()

  for i = 0; i < self.commands.length(); i = i + 1 {
    match self.commands[i] {
      PathCommand::MoveTo(p) => {
        current = p
        subpath_start = p
        has_subpath = true
        has_cursor = true
      }
      PathCommand::LineTo(p) => {
        if !has_subpath {
          if has_cursor {
            ext.include_point(current)
            ext.include_point(p)
            subpath_start = current
            current = p
            has_subpath = true
          } else {
            subpath_start = p
            current = p
            has_subpath = true
            has_cursor = true
          }
        } else {
          ext.include_point(current)
          ext.include_point(p)
          current = p
        }
      }
      PathCommand::QuadTo(c, p) => {
        has_curves = true
        if !has_subpath {
          let start = if has_cursor { current } else { @math.Vec2::zero() }
          subpath_start = start
          current = start
          has_subpath = true
          has_cursor = true
        }
        let (x_lo, x_hi) = quad_extrema_1d(current.x(), c.x(), p.x())
        let (y_lo, y_hi) = quad_extrema_1d(current.y(), c.y(), p.y())
        ext.include_box(x_lo, y_lo, x_hi, y_hi)
        current = p
      }
      PathCommand::CubicTo(c1, c2, p) => {
        has_curves = true
        if !has_subpath {
          let start = if has_cursor { current } else { @math.Vec2::zero() }
          subpath_start = start
          current = start
          has_subpath = true
          has_cursor = true
        }
        let (x_lo, x_hi) = cubic_extrema_1d(current.x(), c1.x(), c2.x(), p.x())
        let (y_lo, y_hi) = cubic_extrema_1d(current.y(), c1.y(), c2.y(), p.y())
        ext.include_box(x_lo, y_lo, x_hi, y_hi)
        current = p
      }
      PathCommand::Close =>
        if has_subpath {
          ext.include_point(current)
          ext.include_point(subpath_start)
          current = subpath_start
          has_subpath = false
        }
    }
  }
  if ext.has_point {
    (Some((ext.min_x, ext.min_y, ext.max_x, ext.max_y)), has_curves)
  } else {
    (None, has_curves)
  }
}

///|
/// Returns the tight local-space bounding rectangle of this path computed from
/// exact analytic quadratic/cubic Bezier extrema.
///
/// Empty paths, isolated `MoveTo` commands, and degenerate 1D horizontal or
/// vertical segments return `Rect::empty()` per `src/math/Rect` conventions.
pub fn VectorPath::bounds(self : VectorPath) -> @math.Rect {
  let (raw, _) = self.raw_extents_and_curves()
  match raw {
    None => @math.Rect::empty()
    Some((min_x, min_y, max_x, max_y)) =>
      @math.Rect::from_ltrb(min_x, min_y, max_x, max_y)
  }
}

///|
/// Returns `true` if `pt` lies inside the filled region of this path according
/// to its `FillRule` (`NonZero` or `EvenOdd`).
///
/// Uses a division-free half-open horizontal `+X` ray winding algorithm that
/// skips horizontal edges and counts vertex intersections without double
/// counting. Open subpaths are implicitly closed for fill testing.
pub fn VectorPath::contains_fill(
  self : VectorPath,
  pt : @math.Vec2,
  tolerance? : Double = DEFAULT_FLATTEN_TOLERANCE,
) -> Bool {
  if !pt.is_finite() {
    return false
  }
  let (raw, _) = self.raw_extents_and_curves()
  let px = pt.x()
  let py = pt.y()
  match raw {
    None => return false
    Some((min_x, min_y, max_x, max_y)) =>
      if px < min_x || px > max_x || py < min_y || py > max_y {
        return false
      }
  }
  let subpaths = self.flatten(tolerance~)
  let mut winding : Int32 = 0
  for s = 0; s < subpaths.length(); s = s + 1 {
    let pts = subpaths[s].points
    let n = pts.length()
    if n < 3 {
      continue
    }
    for i = 0; i < n; i = i + 1 {
      let a = pts[i]
      let b = if i + 1 < n { pts[i + 1] } else { pts[0] }
      let x0 = a.x()
      let y0 = a.y()
      let x1 = b.x()
      let y1 = b.y()
      if y0 <= py {
        if y1 > py {
          let cross = (x1 - x0) * (py - y0) - (y1 - y0) * (px - x0)
          if cross > 0.0 {
            winding = winding + 1
          }
        }
      } else if y1 <= py {
        let cross = (x1 - x0) * (py - y0) - (y1 - y0) * (px - x0)
        if cross < 0.0 {
          winding = winding - 1
        }
      }
    }
  }
  match self.fill_rule {
    FillRule::NonZero => winding != 0
    FillRule::EvenOdd => (winding & 1) != 0
  }
}

///|
priv struct StrokeSegment {
  ax : Double
  ay : Double
  bx : Double
  by : Double
  len : Double
  ux : Double
  uy : Double
}

///|
fn points_coincident(a : @math.Vec2, b : @math.Vec2) -> Bool {
  let dx = b.x() - a.x()
  let dy = b.y() - a.y()
  let scale = 1.0
    .max(a.x().abs())
    .max(a.y().abs())
    .max(b.x().abs())
    .max(b.y().abs())
  let eps = DEDUP_EPS_SCALE * scale
  dx * dx + dy * dy <= eps * eps
}

///|
fn clean_subpath_points(
  pts : Array[@math.Vec2],
  closed : Bool,
) -> Array[@math.Vec2] {
  let clean : Array[@math.Vec2] = []
  for i = 0; i < pts.length(); i = i + 1 {
    let p = pts[i]
    if clean.length() == 0 {
      clean.push(p)
    } else if !points_coincident(clean[clean.length() - 1], p) {
      clean.push(p)
    }
  }
  if closed {
    while clean.length() > 1 &&
          points_coincident(clean[clean.length() - 1], clean[0]) {
      let _ = clean.pop()
    }
  }
  clean
}

///|
fn build_stroke_segments(
  clean : Array[@math.Vec2],
  closed : Bool,
) -> Array[StrokeSegment] {
  let n = clean.length()
  let segs : Array[StrokeSegment] = []
  if n < 2 {
    return segs
  }
  let count = if closed { n } else { n - 1 }
  for i = 0; i < count; i = i + 1 {
    let a = clean[i]
    let b = if i + 1 < n { clean[i + 1] } else { clean[0] }
    let dx = b.x() - a.x()
    let dy = b.y() - a.y()
    let len = (dx * dx + dy * dy).sqrt()
    if len > 0.0 && len.is_finite() {
      segs.push({
        ax: a.x(),
        ay: a.y(),
        bx: b.x(),
        by: b.y(),
        len,
        ux: dx / len,
        uy: dy / len,
      })
    }
  }
  segs
}

///|
fn dist_sq_xy(ax : Double, ay : Double, bx : Double, by : Double) -> Double {
  let dx = ax - bx
  let dy = ay - by
  dx * dx + dy * dy
}

///|
fn hit_cap(
  px : Double,
  py : Double,
  ex : Double,
  ey : Double,
  dir_x : Double,
  dir_y : Double,
  r : Double,
  cap : StrokeCap,
) -> Bool {
  match cap {
    StrokeCap::Butt => false
    StrokeCap::Round => dist_sq_xy(px, py, ex, ey) <= r * r
    StrokeCap::Square => {
      let rx = px - ex
      let ry = py - ey
      let along = rx * dir_x + ry * dir_y
      let perp = (rx * -dir_y + ry * dir_x).abs()
      along >= 0.0 && along <= r && perp <= r
    }
  }
}

///|
fn hit_join(
  px : Double,
  py : Double,
  vx : Double,
  vy : Double,
  in_x : Double,
  in_y : Double,
  out_x : Double,
  out_y : Double,
  r : Double,
  join : StrokeJoin,
  miter_limit : Double,
) -> Bool {
  let dot = in_x * out_x + in_y * out_y
  if dot >= 1.0 - 1.0e-12 {
    return false
  }
  let dx = px - vx
  let dy = py - vy
  let dist_sq = dx * dx + dy * dy
  if !dist_sq.is_finite() {
    return false
  }
  match join {
    StrokeJoin::Round => dist_sq <= r * r
    StrokeJoin::Bevel | StrokeJoin::Miter => {
      let turn = in_x * out_y - in_y * out_x
      // 180-degree foldback: Bevel and Miter (exceeding finite miter_limit)
      // produce no geometry beyond the overlapping segment rectangles.
      if turn.abs() <= 1.0e-12 {
        return false
      }
      let one_plus_dot = 1.0 + dot
      let use_miter = join == StrokeJoin::Miter &&
        one_plus_dot > 1.0e-12 &&
        2.0 <= miter_limit * miter_limit * one_plus_dot
      // Strict radial upper-bound guard in vertex-local coordinates:
      // Bevel and degraded Miter stay within radius `r`;
      // valid Miter stays within `r * miter_limit`.
      let max_r = if use_miter { r * miter_limit } else { r }
      if dist_sq > max_r * max_r {
        return false
      }
      let sign = if turn > 0.0 { 1.0 } else { -1.0 }
      let n_in_x = sign * in_y
      let n_in_y = -sign * in_x
      let n_out_x = sign * out_y
      let n_out_y = -sign * out_x
      // Express vertex-local query Q = (dx, dy) in the outer-normal basis
      // Q = a * n_in + b * n_out (avoiding absolute-coordinate ULP cancellation).
      let det = n_in_x * n_out_y - n_in_y * n_out_x
      if det.abs() <= 1.0e-12 {
        return false
      }
      let a = (dx * n_out_y - dy * n_out_x) / det
      let b = (n_in_x * dy - n_in_y * dx) / det
      if !a.is_finite() || !b.is_finite() || a < 0.0 || b < 0.0 {
        return false
      }
      if use_miter {
        // Exact convex kite (0, O1, M, O2): a >= 0, b >= 0, Q·n_in <= r, Q·n_out <= r.
        let q_dot_in = dx * n_in_x + dy * n_in_y
        let q_dot_out = dx * n_out_x + dy * n_out_y
        q_dot_in <= r && q_dot_out <= r
      } else {
        // Exact convex bevel triangle (0, O1, O2): a >= 0, b >= 0, a + b <= r.
        a + b <= r
      }
    }
  }
}

///|
fn VectorPath::contains_centered_stroke(
  self : VectorPath,
  pt : @math.Vec2,
  r : Double,
  cap : StrokeCap,
  join : StrokeJoin,
  miter_limit : Double,
  tolerance : Double,
) -> Bool {
  if r <= 0.0 || !r.is_finite() {
    return false
  }
  let px = pt.x()
  let py = pt.y()
  let subpaths = self.flatten(tolerance~)
  for s = 0; s < subpaths.length(); s = s + 1 {
    let sp = subpaths[s]
    let raw_pts = sp.points
    if raw_pts.length() == 0 {
      continue
    }
    // Isolated MoveTo (single point, not closed) draws nothing.
    if raw_pts.length() == 1 && !sp.closed {
      continue
    }
    let clean = clean_subpath_points(raw_pts, sp.closed)
    if clean.length() == 0 {
      continue
    }
    if clean.length() == 1 {
      // Degenerate zero-length drawn subpath (e.g. MoveTo + Close or MoveTo + LineTo(same))
      let p = clean[0]
      match cap {
        StrokeCap::Butt => ()
        StrokeCap::Round =>
          if dist_sq_xy(px, py, p.x(), p.y()) <= r * r {
            return true
          }
        StrokeCap::Square =>
          if (px - p.x()).abs() <= r && (py - p.y()).abs() <= r {
            return true
          }
      }
      continue
    }
    let segs = build_stroke_segments(clean, sp.closed)
    let m = segs.length()
    if m == 0 {
      continue
    }
    // 1. Segment body oriented rectangles (naturally implement Butt caps).
    for i = 0; i < m; i = i + 1 {
      let seg = segs[i]
      let rx = px - seg.ax
      let ry = py - seg.ay
      let along = rx * seg.ux + ry * seg.uy
      let perp = (rx * -seg.uy + ry * seg.ux).abs()
      if along >= 0.0 && along <= seg.len && perp <= r {
        return true
      }
    }
    // 2. Open subpath start/end caps.
    if !sp.closed {
      let first = segs[0]
      if hit_cap(px, py, first.ax, first.ay, -first.ux, -first.uy, r, cap) {
        return true
      }
      let last = segs[m - 1]
      if hit_cap(px, py, last.bx, last.by, last.ux, last.uy, r, cap) {
        return true
      }
    }
    // 3. Vertex joins.
    let join_count = if sp.closed { m } else { m - 1 }
    for i = 0; i < join_count; i = i + 1 {
      let s1 = segs[i]
      let s2 = if i + 1 < m { segs[i + 1] } else { segs[0] }
      if hit_join(
          px,
          py,
          s1.bx,
          s1.by,
          s1.ux,
          s1.uy,
          s2.ux,
          s2.uy,
          r,
          join,
          miter_limit,
        ) {
        return true
      }
    }
  }
  false
}

///|
/// Returns `true` if `pt` lies inside the stroked outline of this path under
/// `stroke` (accounting for width, `Butt`/`Round`/`Square` caps,
/// `Miter`/`Round`/`Bevel` joins with miter-limit fallback to `Bevel` and 180°
/// foldback handling, and `Center`/`Inside`/`Outside` alignment).
///
/// Pure open paths have no inside/outside distinction and fall back to `Center`
/// alignment.
pub fn VectorPath::contains_stroke(
  self : VectorPath,
  pt : @math.Vec2,
  stroke : StrokeStyle,
  tolerance? : Double = DEFAULT_FLATTEN_TOLERANCE,
) -> Bool {
  if !stroke.is_visible() || !pt.is_finite() {
    return false
  }
  let tol = sanitize_tolerance(tolerance)
  let has_closed = self.has_closed_subpath()
  let eff_align = if has_closed {
    stroke.alignment()
  } else {
    StrokeAlignment::Center
  }
  match eff_align {
    StrokeAlignment::Center =>
      self.contains_centered_stroke(
        pt,
        stroke.width() * 0.5,
        stroke.cap(),
        stroke.join(),
        stroke.miter_limit(),
        tol,
      )
    StrokeAlignment::Outside =>
      !self.contains_fill(pt, tolerance=tol) &&
      self.contains_centered_stroke(
        pt,
        stroke.width(),
        stroke.cap(),
        stroke.join(),
        stroke.miter_limit(),
        tol,
      )
    StrokeAlignment::Inside =>
      self.contains_fill(pt, tolerance=tol) &&
      self.contains_centered_stroke(
        pt,
        stroke.width(),
        stroke.cap(),
        stroke.join(),
        stroke.miter_limit(),
        tol,
      )
  }
}

///|
fn include_cap_extents(
  ext : Extents,
  ex : Double,
  ey : Double,
  dir_x : Double,
  dir_y : Double,
  r : Double,
  cap : StrokeCap,
) -> Unit {
  match cap {
    StrokeCap::Butt => ()
    StrokeCap::Round => ext.include_box(ex - r, ey - r, ex + r, ey + r)
    StrokeCap::Square => {
      let nx = -dir_y
      let ny = dir_x
      let tip_x = ex + r * dir_x
      let tip_y = ey + r * dir_y
      ext.include_xy(tip_x + r * nx, tip_y + r * ny)
      ext.include_xy(tip_x - r * nx, tip_y - r * ny)
    }
  }
}

///|
fn include_join_extents(
  ext : Extents,
  vx : Double,
  vy : Double,
  in_x : Double,
  in_y : Double,
  out_x : Double,
  out_y : Double,
  r : Double,
  join : StrokeJoin,
  miter_limit : Double,
) -> Unit {
  let dot = in_x * out_x + in_y * out_y
  if dot >= 1.0 - 1.0e-12 {
    return
  }
  match join {
    StrokeJoin::Round => ext.include_box(vx - r, vy - r, vx + r, vy + r)
    StrokeJoin::Bevel => ()
    StrokeJoin::Miter => {
      let turn = in_x * out_y - in_y * out_x
      if turn.abs() <= 1.0e-12 {
        return
      }
      let one_plus_dot = 1.0 + dot
      if one_plus_dot > 1.0e-12 &&
        2.0 <= miter_limit * miter_limit * one_plus_dot {
        let sign = if turn > 0.0 { 1.0 } else { -1.0 }
        let n_in_x = sign * in_y
        let n_in_y = -sign * in_x
        let n_out_x = sign * out_y
        let n_out_y = -sign * out_x
        let scale = r / one_plus_dot
        ext.include_xy(
          vx + scale * (n_in_x + n_out_x),
          vy + scale * (n_in_y + n_out_y),
        )
      }
    }
  }
}

///|
/// Computes the local-space ink bounding rectangle of this path's stroke under
/// `stroke`, expanding before constructing `Rect` so 1D horizontal/vertical
/// stroked segments and degenerate closed dots with Round/Square caps yield
/// accurate non-empty bounds rather than `Rect::empty()`.
pub fn VectorPath::stroke_bounds(
  self : VectorPath,
  stroke : StrokeStyle,
  tolerance? : Double = DEFAULT_FLATTEN_TOLERANCE,
) -> @math.Rect {
  if !stroke.is_visible() {
    return @math.Rect::empty()
  }
  let has_closed = self.has_closed_subpath()
  let eff_align = if has_closed {
    stroke.alignment()
  } else {
    StrokeAlignment::Center
  }
  if eff_align == StrokeAlignment::Inside {
    // An inside stroke is strictly contained within the filled interior.
    return self.bounds()
  }
  let r = match eff_align {
    StrokeAlignment::Outside => stroke.width()
    StrokeAlignment::Center | StrokeAlignment::Inside => stroke.width() * 0.5
  }
  if r <= 0.0 || !r.is_finite() {
    return @math.Rect::empty()
  }
  let tol = sanitize_tolerance(tolerance)
  let ext = Extents::new()
  let cap = stroke.cap()
  let join = stroke.join()
  let miter_limit = stroke.miter_limit()
  let subpaths = self.flatten(tolerance=tol)

  for s = 0; s < subpaths.length(); s = s + 1 {
    let sp = subpaths[s]
    let raw_pts = sp.points
    if raw_pts.length() == 0 || (raw_pts.length() == 1 && !sp.closed) {
      continue
    }
    let clean = clean_subpath_points(raw_pts, sp.closed)
    if clean.length() == 0 {
      continue
    }
    if clean.length() == 1 {
      let p = clean[0]
      match cap {
        StrokeCap::Butt => ()
        StrokeCap::Round | StrokeCap::Square =>
          ext.include_box(p.x() - r, p.y() - r, p.x() + r, p.y() + r)
      }
      continue
    }
    let segs = build_stroke_segments(clean, sp.closed)
    let m = segs.length()
    if m == 0 {
      continue
    }
    for i = 0; i < m; i = i + 1 {
      let seg = segs[i]
      let nx = -seg.uy
      let ny = seg.ux
      ext.include_xy(seg.ax + r * nx, seg.ay + r * ny)
      ext.include_xy(seg.ax - r * nx, seg.ay - r * ny)
      ext.include_xy(seg.bx + r * nx, seg.by + r * ny)
      ext.include_xy(seg.bx - r * nx, seg.by - r * ny)
    }
    if !sp.closed {
      let first = segs[0]
      include_cap_extents(
        ext,
        first.ax,
        first.ay,
        -first.ux,
        -first.uy,
        r,
        cap,
      )
      let last = segs[m - 1]
      include_cap_extents(ext, last.bx, last.by, last.ux, last.uy, r, cap)
    }
    let join_count = if sp.closed { m } else { m - 1 }
    for i = 0; i < join_count; i = i + 1 {
      let s1 = segs[i]
      let s2 = if i + 1 < m { segs[i + 1] } else { segs[0] }
      include_join_extents(
        ext,
        s1.bx,
        s1.by,
        s1.ux,
        s1.uy,
        s2.ux,
        s2.uy,
        r,
        join,
        miter_limit,
      )
    }
  }
  // When curved segments are present, also include exact analytic curve extrema
  // expanded by `r` so no curved ink pixel between chord samples can ever be
  // missed regardless of flattening tolerance.
  let (raw, has_curves) = self.raw_extents_and_curves()
  if has_curves {
    match raw {
      Some((min_x, min_y, max_x, max_y)) =>
        ext.include_box(min_x - r, min_y - r, max_x + r, max_y + r)
      None => ()
    }
  }
  ext.to_rect()
}
