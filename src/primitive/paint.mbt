///|
const DEFAULT_MITER_LIMIT : Double = 4.0

///|
const SQRT2 : Double = 1.4142135623730951

///|
const SHADOW_BLUR_SIGMA_FACTOR : Double = 3.0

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
fn sanitize_miter_limit(v : Double) -> Double {
  if !v.is_finite() {
    DEFAULT_MITER_LIMIT
  } else if v < 1.0 {
    1.0
  } else {
    v
  }
}

///|
fn has_visible_stop(stops : Array[GradientStop]) -> Bool {
  for i = 0; i < stops.length(); i = i + 1 {
    if !stops[i].color.is_transparent() {
      return true
    }
  }
  false
}

///|
/// Normalized color stop in a gradient (`offset` clamped to `[0.0, 1.0]`).
#valtype
#derive(Eq, Hash, Debug)
pub struct GradientStop {
  priv offset : Double
  priv color : @math.Color
}

///|
/// Constructs a `GradientStop`, clamping `offset` to `[0.0, 1.0]` with
/// non-finite values and `-0.0` sanitized to `0.0`.
pub fn GradientStop::new(offset : Double, color : @math.Color) -> GradientStop {
  { offset: clamp_unit(offset), color }
}

///|
/// Stop position in `[0.0, 1.0]`.
pub fn GradientStop::offset(self : GradientStop) -> Double {
  self.offset
}

///|
/// Stop color.
pub fn GradientStop::color(self : GradientStop) -> @math.Color {
  self.color
}

///|
/// Immutable linear gradient brush between `start` and `end` in local logical
/// coordinates.
#derive(Eq, Hash, Debug)
pub struct LinearGradient {
  priv start : @math.Vec2
  priv end : @math.Vec2
  priv stops : Array[GradientStop]
}

///|
/// Constructs a `LinearGradient`, defensively copying `stops`.
pub fn LinearGradient::new(
  start : @math.Vec2,
  end : @math.Vec2,
  stops : Array[GradientStop],
) -> LinearGradient {
  { start, end, stops: stops.copy() }
}

///|
/// Gradient start point in local coordinates.
pub fn LinearGradient::start(self : LinearGradient) -> @math.Vec2 {
  self.start
}

///|
/// Gradient end point in local coordinates.
pub fn LinearGradient::end(self : LinearGradient) -> @math.Vec2 {
  self.end
}

///|
/// Returns a defensive copy of the gradient's color stops.
pub fn LinearGradient::stops(self : LinearGradient) -> Array[GradientStop] {
  self.stops.copy()
}

///|
/// Number of stops in this linear gradient.
pub fn LinearGradient::stop_count(self : LinearGradient) -> Int32 {
  self.stops.length()
}

///|
/// Returns `true` when at least one non-transparent stop is present.
pub fn LinearGradient::is_visible(self : LinearGradient) -> Bool {
  self.stops.length() > 0 && has_visible_stop(self.stops)
}

///|
/// Immutable radial gradient brush centered at `center` with non-negative
/// `radius`.
#derive(Eq, Hash, Debug)
pub struct RadialGradient {
  priv center : @math.Vec2
  priv radius : Double
  priv stops : Array[GradientStop]
}

///|
/// Constructs a `RadialGradient`, sanitizing `radius` to a finite non-negative
/// value and defensively copying `stops`.
pub fn RadialGradient::new(
  center : @math.Vec2,
  radius : Double,
  stops : Array[GradientStop],
) -> RadialGradient {
  { center, radius: sanitize_non_negative(radius), stops: stops.copy() }
}

///|
/// Center point in local coordinates.
pub fn RadialGradient::center(self : RadialGradient) -> @math.Vec2 {
  self.center
}

///|
/// Non-negative finite gradient radius in logical pixels.
pub fn RadialGradient::radius(self : RadialGradient) -> Double {
  self.radius
}

///|
/// Returns a defensive copy of the gradient's color stops.
pub fn RadialGradient::stops(self : RadialGradient) -> Array[GradientStop] {
  self.stops.copy()
}

///|
/// Number of stops in this radial gradient.
pub fn RadialGradient::stop_count(self : RadialGradient) -> Int32 {
  self.stops.length()
}

///|
/// Returns `true` when `radius > 0.0` and at least one non-transparent stop is
/// present.
pub fn RadialGradient::is_visible(self : RadialGradient) -> Bool {
  self.radius > 0.0 && self.stops.length() > 0 && has_visible_stop(self.stops)
}

///|
/// 2D fill or stroke brush algebraic type.
#derive(Eq, Hash, Debug)
pub(all) enum Paint {
  None
  Solid(@math.Color)
  LinearGradient(LinearGradient)
  RadialGradient(RadialGradient)
}

///|
/// Returns `Paint::None`.
pub fn Paint::none() -> Paint {
  Paint::None
}

///|
/// Constructs a solid-color `Paint`.
pub fn Paint::solid(color : @math.Color) -> Paint {
  Paint::Solid(color)
}

///|
/// Constructs a `Paint::LinearGradient`, defensively copying `stops`.
pub fn Paint::linear_gradient(
  start : @math.Vec2,
  end : @math.Vec2,
  stops : Array[GradientStop],
) -> Paint {
  Paint::LinearGradient(LinearGradient::new(start, end, stops))
}

///|
/// Constructs a `Paint::RadialGradient`, sanitizing `radius` and defensively
/// copying `stops`.
pub fn Paint::radial_gradient(
  center : @math.Vec2,
  radius : Double,
  stops : Array[GradientStop],
) -> Paint {
  Paint::RadialGradient(RadialGradient::new(center, radius, stops))
}

///|
/// Returns `true` when this paint is `Paint::None`.
pub fn Paint::is_none(self : Paint) -> Bool {
  match self {
    Paint::None => true
    _ => false
  }
}

///|
/// Returns `true` when this paint can emit at least one non-transparent pixel.
pub fn Paint::is_visible(self : Paint) -> Bool {
  match self {
    Paint::None => false
    Paint::Solid(c) => !c.is_transparent()
    Paint::LinearGradient(g) => g.is_visible()
    Paint::RadialGradient(g) => g.is_visible()
  }
}

///|
/// Compositing / blending mode for scene nodes and layers.
#derive(Eq, Hash, Debug)
pub(all) enum BlendMode {
  Normal
  Multiply
  Screen
  Overlay
  Darken
  Lighten
  PlusLighter
  SrcIn
  DstIn
  Clear
}

///|
/// Open subpath endpoint cap geometry.
#derive(Eq, Hash, Debug)
pub(all) enum StrokeCap {
  Butt
  Round
  Square
}

///|
/// Vertex corner join geometry between adjacent stroke segments.
#derive(Eq, Hash, Debug)
pub(all) enum StrokeJoin {
  Miter
  Round
  Bevel
}

///|
/// Stroke placement relative to a closed shape's boundary.
#derive(Eq, Hash, Debug)
pub(all) enum StrokeAlignment {
  Center
  Inside
  Outside
}

///|
/// Immutable stroke style with finite non-negative `width` and sanitized
/// `miter_limit >= 1.0`.
#derive(Eq, Hash, Debug)
pub struct StrokeStyle {
  priv width : Double
  priv paint : Paint
  priv cap : StrokeCap
  priv join : StrokeJoin
  priv miter_limit : Double
  priv alignment : StrokeAlignment
}

///|
/// Constructs a `StrokeStyle` with sanitized `width` (`>= 0.0`) and
/// `miter_limit` (non-finite -> `4.0`, `< 1.0` -> `1.0`).
pub fn StrokeStyle::new(
  width : Double,
  paint : Paint,
  cap? : StrokeCap = StrokeCap::Butt,
  join? : StrokeJoin = StrokeJoin::Miter,
  miter_limit? : Double = DEFAULT_MITER_LIMIT,
  alignment? : StrokeAlignment = StrokeAlignment::Center,
) -> StrokeStyle {
  {
    width: sanitize_non_negative(width),
    paint,
    cap,
    join,
    miter_limit: sanitize_miter_limit(miter_limit),
    alignment,
  }
}

///|
/// Convenience constructor for a solid-color `StrokeStyle`.
pub fn StrokeStyle::solid(
  width : Double,
  color : @math.Color,
  cap? : StrokeCap = StrokeCap::Butt,
  join? : StrokeJoin = StrokeJoin::Miter,
  miter_limit? : Double = DEFAULT_MITER_LIMIT,
  alignment? : StrokeAlignment = StrokeAlignment::Center,
) -> StrokeStyle {
  StrokeStyle::new(
    width,
    Paint::Solid(color),
    cap~,
    join~,
    miter_limit~,
    alignment~,
  )
}

///|
/// Stroke width in logical pixels (`>= 0.0`).
pub fn StrokeStyle::width(self : StrokeStyle) -> Double {
  self.width
}

///|
/// Stroke brush.
pub fn StrokeStyle::paint(self : StrokeStyle) -> Paint {
  self.paint
}

///|
/// Endpoint cap style.
pub fn StrokeStyle::cap(self : StrokeStyle) -> StrokeCap {
  self.cap
}

///|
/// Corner join style.
pub fn StrokeStyle::join(self : StrokeStyle) -> StrokeJoin {
  self.join
}

///|
/// Miter length-to-half-width ratio limit (`>= 1.0`, default `4.0`).
pub fn StrokeStyle::miter_limit(self : StrokeStyle) -> Double {
  self.miter_limit
}

///|
/// Stroke alignment relative to the path boundary.
pub fn StrokeStyle::alignment(self : StrokeStyle) -> StrokeAlignment {
  self.alignment
}

///|
/// Returns a copy with sanitized `width`.
pub fn StrokeStyle::with_width(
  self : StrokeStyle,
  width : Double,
) -> StrokeStyle {
  { ..self, width: sanitize_non_negative(width) }
}

///|
/// Returns a copy with `paint`.
pub fn StrokeStyle::with_paint(
  self : StrokeStyle,
  paint : Paint,
) -> StrokeStyle {
  { ..self, paint }
}

///|
/// Returns a copy with `cap`.
pub fn StrokeStyle::with_cap(
  self : StrokeStyle,
  cap : StrokeCap,
) -> StrokeStyle {
  { ..self, cap }
}

///|
/// Returns a copy with `join`.
pub fn StrokeStyle::with_join(
  self : StrokeStyle,
  join : StrokeJoin,
) -> StrokeStyle {
  { ..self, join }
}

///|
/// Returns a copy with sanitized `miter_limit`.
pub fn StrokeStyle::with_miter_limit(
  self : StrokeStyle,
  miter_limit : Double,
) -> StrokeStyle {
  { ..self, miter_limit: sanitize_miter_limit(miter_limit) }
}

///|
/// Returns a copy with `alignment`.
pub fn StrokeStyle::with_alignment(
  self : StrokeStyle,
  alignment : StrokeAlignment,
) -> StrokeStyle {
  { ..self, alignment }
}

///|
/// Returns `true` when `width > 0.0` and `paint.is_visible()`.
pub fn StrokeStyle::is_visible(self : StrokeStyle) -> Bool {
  self.width > 0.0 && self.paint.is_visible()
}

///|
/// Outward ink expansion in logical pixels for an axis-aligned box border.
pub fn StrokeStyle::box_outset(self : StrokeStyle) -> Double {
  if !self.is_visible() {
    return 0.0
  }
  match self.alignment {
    StrokeAlignment::Inside => 0.0
    StrokeAlignment::Center => sanitize_non_negative(self.width * 0.5)
    StrokeAlignment::Outside => self.width
  }
}

///|
/// Conservative outward ink expansion upper bound for an arbitrary vector path,
/// matching `contains_stroke` alignment fallback semantics for open paths.
pub fn StrokeStyle::effective_path_outset(
  self : StrokeStyle,
  has_closed_subpath : Bool,
) -> Double {
  if !self.is_visible() {
    return 0.0
  }
  let eff_align = if has_closed_subpath {
    self.alignment
  } else {
    StrokeAlignment::Center
  }
  let base = match eff_align {
    StrokeAlignment::Inside => 0.0
    StrokeAlignment::Center => self.width * 0.5
    StrokeAlignment::Outside => self.width
  }
  if base <= 0.0 {
    return 0.0
  }
  let mut factor = 1.0
  if self.cap == StrokeCap::Square && SQRT2 > factor {
    factor = SQRT2
  }
  if self.join == StrokeJoin::Miter && self.miter_limit > factor {
    factor = self.miter_limit
  }
  sanitize_non_negative(base * factor)
}

///|
/// Immutable drop or inset box shadow with guaranteed finite parameters.
#valtype
#derive(Eq, Hash, Debug)
pub struct BoxShadow {
  priv offset : @math.Vec2
  priv blur_radius : Double
  priv spread_radius : Double
  priv color : @math.Color
  priv inset : Bool
}

///|
/// Constructs a `BoxShadow`, sanitizing `blur_radius` to finite `>= 0.0` and
/// `spread_radius` to finite (negative spread allowed).
pub fn BoxShadow::new(
  offset : @math.Vec2,
  blur_radius : Double,
  spread_radius : Double,
  color : @math.Color,
  inset? : Bool = false,
) -> BoxShadow {
  {
    offset,
    blur_radius: sanitize_non_negative(blur_radius),
    spread_radius: sanitize_finite(spread_radius),
    color,
    inset,
  }
}

///|
/// Shadow offset in logical pixels (`+X` right, `+Y` down).
pub fn BoxShadow::offset(self : BoxShadow) -> @math.Vec2 {
  self.offset
}

///|
/// Non-negative finite blur radius in logical pixels.
pub fn BoxShadow::blur_radius(self : BoxShadow) -> Double {
  self.blur_radius
}

///|
/// Finite spread radius in logical pixels (may be negative).
pub fn BoxShadow::spread_radius(self : BoxShadow) -> Double {
  self.spread_radius
}

///|
/// Shadow color.
pub fn BoxShadow::color(self : BoxShadow) -> @math.Color {
  self.color
}

///|
/// Returns `true` when this shadow is drawn inside the box boundary.
pub fn BoxShadow::inset(self : BoxShadow) -> Bool {
  self.inset
}

///|
/// Returns `true` when the shadow color is not fully transparent.
pub fn BoxShadow::is_visible(self : BoxShadow) -> Bool {
  !self.color.is_transparent()
}

///|
/// Conservative Gaussian kernel coverage extent (`3.0 * blur_radius`) ensuring
/// zero clipped shadow trails across both 1σ and 2σ rasterizers.
pub fn BoxShadow::blur_extent(self : BoxShadow) -> Double {
  sanitize_non_negative(SHADOW_BLUR_SIGMA_FACTOR * self.blur_radius)
}

///|
/// Non-negative four-sided ink outset edges `(top, right, bottom, left)` for
/// this shadow. Returns `Edges::zero()` for inset or fully transparent shadows.
pub fn BoxShadow::outset_edges(self : BoxShadow) -> @math.Edges {
  if self.inset || !self.is_visible() {
    return @math.Edges::zero()
  }
  let e = self.spread_radius + self.blur_extent()
  let ox = self.offset.x()
  let oy = self.offset.y()
  @math.Edges::new(
    sanitize_non_negative(e - oy),
    sanitize_non_negative(e + ox),
    sanitize_non_negative(e + oy),
    sanitize_non_negative(e - ox),
  )
}

///|
/// Exact local-space ink bounds for this shadow cast by `box_rect`.
///
/// Returns `Rect::empty()` when the shadow is `inset`, fully transparent,
/// `box_rect` is empty, or a negative `spread_radius` collapses the spread
/// shape to empty.
pub fn BoxShadow::local_bounds(
  self : BoxShadow,
  box_rect : @math.Rect,
) -> @math.Rect {
  if self.inset || !self.is_visible() || box_rect.is_empty() {
    return @math.Rect::empty()
  }
  let spread_rect = box_rect.inflate(self.spread_radius, self.spread_radius)
  if spread_rect.is_empty() {
    return @math.Rect::empty()
  }
  let blur = self.blur_extent()
  spread_rect.translate(self.offset).inflate(blur, blur)
}
