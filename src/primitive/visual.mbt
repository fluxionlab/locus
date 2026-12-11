///|
/// Local-space clipping geometry attached to a scene node.
///
/// `ClipShape::None` applies no clipping. `Rect`, `RoundedRect`, and `Path`
/// clip descendant content and narrow-phase hit-testing to their exact
/// local-space shapes.
#derive(Eq, Hash, Debug)
pub(all) enum ClipShape {
  None
  Rect(@math.Rect)
  RoundedRect(@math.RoundedRect)
  Path(VectorPath)
}

///|
/// Returns `ClipShape::None`.
pub fn ClipShape::none() -> ClipShape {
  ClipShape::None
}

///|
/// Constructs a rectangular `ClipShape`.
pub fn ClipShape::rect(rect : @math.Rect) -> ClipShape {
  ClipShape::Rect(rect)
}

///|
/// Constructs a rounded-rectangular `ClipShape`.
pub fn ClipShape::rounded_rect(rrect : @math.RoundedRect) -> ClipShape {
  ClipShape::RoundedRect(rrect)
}

///|
/// Constructs an arbitrary vector-path `ClipShape`.
pub fn ClipShape::path(path : VectorPath) -> ClipShape {
  ClipShape::Path(path)
}

///|
/// Returns `true` when no clip shape is active (`ClipShape::None`).
pub fn ClipShape::is_none(self : ClipShape) -> Bool {
  match self {
    ClipShape::None => true
    _ => false
  }
}

///|
/// Tests whether local point `pt` lies inside this clip shape.
///
/// `ClipShape::None` always returns `true`. `Rect` and `RoundedRect` delegate
/// to their exact half-open / quarter-ellipse containment tests, and `Path`
/// delegates to `VectorPath::contains_fill`.
pub fn ClipShape::contains_local_point(
  self : ClipShape,
  pt : @math.Vec2,
  tolerance~ : Double = DEFAULT_FLATTEN_TOLERANCE,
) -> Bool {
  match self {
    ClipShape::None => true
    ClipShape::Rect(r) => r.contains_point(pt)
    ClipShape::RoundedRect(rr) => rr.contains_point(pt)
    ClipShape::Path(p) => p.contains_fill(pt, tolerance~)
  }
}

///|
/// Returns the local-space axis-aligned bounding box of this clip shape, or
/// `None` when `self` is `ClipShape::None`.
///
/// Note: An empty clip shape (e.g. `ClipShape::Rect(Rect::empty())`) returns
/// `Some(Rect::empty())` so downstream clip intersection correctly clips out
/// all descendant ink rather than treating it as unclipped.
pub fn ClipShape::local_aabb(self : ClipShape) -> @math.Rect? {
  match self {
    ClipShape::None => None
    ClipShape::Rect(r) => Some(r)
    ClipShape::RoundedRect(rr) => Some(rr.rect())
    ClipShape::Path(p) => Some(p.bounds())
  }
}

///|
/// Pointer hit-testing participation policy for a scene node and its subtree.
#derive(Eq, Hash, Debug)
pub(all) enum PointerEvents {
  Auto
  None
  BoxNone
  BoxOnly
}

///|
/// Returns `true` when the node itself may be hit-tested (`Auto` or `BoxOnly`).
pub fn PointerEvents::tests_self(self : PointerEvents) -> Bool {
  match self {
    PointerEvents::Auto | PointerEvents::BoxOnly => true
    PointerEvents::None | PointerEvents::BoxNone => false
  }
}

///|
/// Returns `true` when the node's descendants may be hit-tested (`Auto` or
/// `BoxNone`).
pub fn PointerEvents::tests_children(self : PointerEvents) -> Bool {
  match self {
    PointerEvents::Auto | PointerEvents::BoxNone => true
    PointerEvents::None | PointerEvents::BoxOnly => false
  }
}

///|
/// Line decoration rendered alongside a shaped text run.
#derive(Eq, Hash, Debug)
pub(all) enum TextDecoration {
  None
  Underline
  LineThrough
  Overline
}

///|
/// Text foreground color and decoration style for `VisualKind::TextRun`.
///
/// By architectural invariant (single source of truth), `TextRunVisual`
/// intentionally does NOT store `ShapedTextId` or `first_baseline`; those
/// lifecycle-managed geometry slots belong exclusively to `SceneGraph`.
#derive(Eq, Hash, Debug)
pub struct TextRunVisual {
  priv color : @math.Color
  priv decoration : TextDecoration
  priv decoration_color : @math.Color?
  priv decoration_thickness : Double
}

///|
/// Constructs a `TextRunVisual`, sanitizing `decoration_thickness` to a finite
/// non-negative value.
pub fn TextRunVisual::new(
  color : @math.Color,
  decoration~ : TextDecoration = TextDecoration::None,
  decoration_color~ : @math.Color? = None,
  decoration_thickness~ : Double = 1.0,
) -> TextRunVisual {
  {
    color,
    decoration,
    decoration_color,
    decoration_thickness: sanitize_non_negative(decoration_thickness),
  }
}

///|
/// Foreground glyph color.
pub fn TextRunVisual::color(self : TextRunVisual) -> @math.Color {
  self.color
}

///|
/// Text line decoration kind.
pub fn TextRunVisual::decoration(self : TextRunVisual) -> TextDecoration {
  self.decoration
}

///|
/// Optional override color for the text decoration (`None` inherits `color`).
pub fn TextRunVisual::decoration_color(self : TextRunVisual) -> @math.Color? {
  self.decoration_color
}

///|
/// Non-negative finite decoration line thickness in logical pixels.
pub fn TextRunVisual::decoration_thickness(self : TextRunVisual) -> Double {
  self.decoration_thickness
}

///|
/// Returns `true` when the decoration is active, has positive thickness, and
/// resolves to a non-transparent color.
pub fn TextRunVisual::has_visible_decoration(self : TextRunVisual) -> Bool {
  if self.decoration == TextDecoration::None || self.decoration_thickness <= 0.0 {
    return false
  }
  let eff_color = match self.decoration_color {
    Some(c) => c
    None => self.color
  }
  !eff_color.is_transparent()
}

///|
/// Returns `true` when either the text color or its decoration emits visible ink.
pub fn TextRunVisual::is_visible(self : TextRunVisual) -> Bool {
  !self.color.is_transparent() || self.has_visible_decoration()
}

///|
/// Returns a copy with updated foreground `color`.
pub fn TextRunVisual::with_color(
  self : TextRunVisual,
  color : @math.Color,
) -> TextRunVisual {
  { ..self, color, }
}

///|
/// Returns a copy with updated `decoration`.
pub fn TextRunVisual::with_decoration(
  self : TextRunVisual,
  decoration : TextDecoration,
) -> TextRunVisual {
  { ..self, decoration, }
}

///|
/// Returns a copy with updated `decoration_color`.
pub fn TextRunVisual::with_decoration_color(
  self : TextRunVisual,
  decoration_color : @math.Color?,
) -> TextRunVisual {
  { ..self, decoration_color, }
}

///|
/// Returns a copy with sanitized `decoration_thickness`.
pub fn TextRunVisual::with_decoration_thickness(
  self : TextRunVisual,
  decoration_thickness : Double,
) -> TextRunVisual {
  { ..self, decoration_thickness: sanitize_non_negative(decoration_thickness), }
}

///|
/// Content fitting mode for `ImageVisual`.
#derive(Eq, Hash, Debug)
pub(all) enum ImageFit {
  Fill
  Contain
  Cover
  ScaleDown
  None
}

///|
/// External image reference paired with optional source crop, fitting mode, and
/// destination corner radii.
#derive(Eq, Hash, Debug)
pub struct ImageVisual {
  priv image : ImageId
  priv source_rect : @math.Rect?
  priv fit : ImageFit
  priv radii : @math.CornerRadii
}

///|
/// Constructs an `ImageVisual`.
pub fn ImageVisual::new(
  image : ImageId,
  source_rect~ : @math.Rect? = None,
  fit~ : ImageFit = ImageFit::Fill,
  radii~ : @math.CornerRadii = @math.CornerRadii::zero(),
) -> ImageVisual {
  { image, source_rect, fit, radii, }
}

///|
/// External image resource handle.
pub fn ImageVisual::image(self : ImageVisual) -> ImageId {
  self.image
}

///|
/// Optional sub-rectangle in source image coordinates (`None` uses full image).
pub fn ImageVisual::source_rect(self : ImageVisual) -> @math.Rect? {
  self.source_rect
}

///|
/// Content fit mode inside the destination box.
pub fn ImageVisual::fit(self : ImageVisual) -> ImageFit {
  self.fit
}

///|
/// Corner radii applied when rendering and hit-testing the destination image box.
pub fn ImageVisual::radii(self : ImageVisual) -> @math.CornerRadii {
  self.radii
}

///|
/// Returns `true` when `image` references a valid external image handle.
pub fn ImageVisual::is_visible(self : ImageVisual) -> Bool {
  self.image.is_valid()
}

///|
/// Narrow-phase local point containment inside this image's rounded box.
pub fn ImageVisual::contains_local_point(
  self : ImageVisual,
  box_size : @math.Size,
  pt : @math.Vec2,
) -> Bool {
  if !self.image.is_valid() {
    return false
  }
  let box_rect = @math.Rect::from_origin_size(@math.Vec2::zero(), box_size)
  if box_rect.is_empty() {
    return false
  }
  @math.RoundedRect::new(box_rect, self.radii).contains_point(pt)
}

///|
/// Returns a copy with updated `image`.
pub fn ImageVisual::with_image(
  self : ImageVisual,
  image : ImageId,
) -> ImageVisual {
  { ..self, image, }
}

///|
/// Returns a copy with updated `source_rect`.
pub fn ImageVisual::with_source_rect(
  self : ImageVisual,
  source_rect : @math.Rect?,
) -> ImageVisual {
  { ..self, source_rect, }
}

///|
/// Returns a copy with updated `fit`.
pub fn ImageVisual::with_fit(self : ImageVisual, fit : ImageFit) -> ImageVisual {
  { ..self, fit, }
}

///|
/// Returns a copy with updated `radii`.
pub fn ImageVisual::with_radii(
  self : ImageVisual,
  radii : @math.CornerRadii,
) -> ImageVisual {
  { ..self, radii, }
}

///|
/// Rounded border/fill/shadow box visual description.
#derive(Eq, Hash, Debug)
pub struct BoxVisual {
  priv fill : Paint
  priv radii : @math.CornerRadii
  priv stroke : StrokeStyle?
  priv shadows : Array[BoxShadow]
}

///|
/// Constructs a `BoxVisual`, defensively copying `shadows`.
pub fn BoxVisual::new(
  fill~ : Paint = Paint::None,
  radii~ : @math.CornerRadii = @math.CornerRadii::zero(),
  stroke~ : StrokeStyle? = None,
  shadows~ : Array[BoxShadow] = [],
) -> BoxVisual {
  { fill, radii, stroke, shadows: shadows.copy(), }
}

///|
/// Convenience constructor for a solid-filled `BoxVisual`, defensively copying
/// `shadows`.
pub fn BoxVisual::solid(
  color : @math.Color,
  radii~ : @math.CornerRadii = @math.CornerRadii::zero(),
  stroke~ : StrokeStyle? = None,
  shadows~ : Array[BoxShadow] = [],
) -> BoxVisual {
  { fill: Paint::Solid(color), radii, stroke, shadows: shadows.copy(), }
}

///|
/// Interior fill brush.
pub fn BoxVisual::fill(self : BoxVisual) -> Paint {
  self.fill
}

///|
/// Independent elliptical corner radii.
pub fn BoxVisual::radii(self : BoxVisual) -> @math.CornerRadii {
  self.radii
}

///|
/// Optional border stroke style.
pub fn BoxVisual::stroke(self : BoxVisual) -> StrokeStyle? {
  self.stroke
}

///|
/// Returns a defensive copy of the shadow list.
pub fn BoxVisual::shadows(self : BoxVisual) -> Array[BoxShadow] {
  self.shadows.copy()
}

///|
/// Number of shadows attached to this box.
pub fn BoxVisual::shadow_count(self : BoxVisual) -> Int32 {
  self.shadows.length()
}

///|
/// Returns a copy with updated `fill`.
pub fn BoxVisual::with_fill(self : BoxVisual, fill : Paint) -> BoxVisual {
  { ..self, fill, shadows: self.shadows.copy(), }
}

///|
/// Returns a copy with updated `radii`.
pub fn BoxVisual::with_radii(
  self : BoxVisual,
  radii : @math.CornerRadii,
) -> BoxVisual {
  { ..self, radii, shadows: self.shadows.copy(), }
}

///|
/// Returns a copy with updated `stroke`.
pub fn BoxVisual::with_stroke(
  self : BoxVisual,
  stroke : StrokeStyle?,
) -> BoxVisual {
  { ..self, stroke, shadows: self.shadows.copy(), }
}

///|
/// Returns a copy with defensively copied `shadows`.
pub fn BoxVisual::with_shadows(
  self : BoxVisual,
  shadows : Array[BoxShadow],
) -> BoxVisual {
  { ..self, shadows: shadows.copy(), }
}

///|
/// Four-sided non-negative ink outset contributed by visible border stroke and
/// visible drop shadows (inset and transparent shadows contribute zero).
pub fn BoxVisual::outset_edges(self : BoxVisual) -> @math.Edges {
  let mut out = @math.Edges::zero()
  match self.stroke {
    Some(s) =>
      if s.is_visible() {
        let bo = s.box_outset()
        if bo > 0.0 {
          out = out.max(@math.Edges::all(bo))
        }
      }
    None => ()
  }
  for i = 0; i < self.shadows.length(); i = i + 1 {
    out = out.max(self.shadows[i].outset_edges())
  }
  out
}

///|
/// Exact local-space ink bounding rectangle of this box for `box_size`,
/// aggregating visible fill, visible inset shadows, visible border stroke
/// (accounting for alignment), and each visible drop shadow's exact local
/// bounds (offset, positive/negative spread collapse, and 3x blur extent).
pub fn BoxVisual::local_ink_bounds(
  self : BoxVisual,
  box_size : @math.Size,
) -> @math.Rect {
  let box_rect = @math.Rect::from_origin_size(@math.Vec2::zero(), box_size)
  if box_rect.is_empty() {
    return @math.Rect::empty()
  }
  let mut bounds = @math.Rect::empty()
  if self.fill.is_visible() {
    bounds = bounds.union(box_rect)
  }
  match self.stroke {
    Some(s) =>
      if s.is_visible() {
        let bo = s.box_outset()
        let stroke_rect = if bo > 0.0 {
          box_rect.outset(@math.Edges::all(bo))
        } else {
          box_rect
        }
        bounds = bounds.union(stroke_rect)
      }
    None => ()
  }
  for i = 0; i < self.shadows.length(); i = i + 1 {
    let sh = self.shadows[i]
    if !sh.is_visible() {
      continue
    }
    if sh.inset() {
      bounds = bounds.union(box_rect)
    } else {
      bounds = bounds.union(sh.local_bounds(box_rect))
    }
  }
  bounds
}

///|
/// Narrow-phase local point containment for `BoxVisual`, accurately respecting
/// rounded corner cutoffs and concentric outward border stroke expansion
/// (`Center`/`Outside`). Drop shadows do not expand the hit region.
pub fn BoxVisual::contains_local_point(
  self : BoxVisual,
  box_size : @math.Size,
  pt : @math.Vec2,
) -> Bool {
  let box_rect = @math.Rect::from_origin_size(@math.Vec2::zero(), box_size)
  if box_rect.is_empty() {
    return false
  }
  let base_rrect = @math.RoundedRect::new(box_rect, self.radii)
  let outset = match self.stroke {
    Some(s) => s.box_outset()
    None => 0.0
  }
  let hit_rrect = if outset > 0.0 {
    base_rrect.outset(@math.Edges::all(outset))
  } else {
    base_rrect
  }
  hit_rrect.contains_point(pt)
}

///|
/// Free-form 2D vector path visual description with optional fill and stroke.
#derive(Eq, Hash, Debug)
pub struct PathVisual {
  priv path : VectorPath
  priv fill : Paint
  priv stroke : StrokeStyle?
}

///|
/// Constructs a `PathVisual`.
pub fn PathVisual::new(
  path : VectorPath,
  fill~ : Paint = Paint::None,
  stroke~ : StrokeStyle? = None,
) -> PathVisual {
  { path, fill, stroke, }
}

///|
/// Convenience constructor for a fill-only `PathVisual`.
pub fn PathVisual::filled(path : VectorPath, fill : Paint) -> PathVisual {
  { path, fill, stroke: None, }
}

///|
/// Convenience constructor for a stroke-only `PathVisual`.
pub fn PathVisual::stroked(
  path : VectorPath,
  stroke : StrokeStyle,
) -> PathVisual {
  { path, fill: Paint::None, stroke: Some(stroke), }
}

///|
/// Underlying immutable `VectorPath`.
pub fn PathVisual::path(self : PathVisual) -> VectorPath {
  self.path
}

///|
/// Fill brush.
pub fn PathVisual::fill(self : PathVisual) -> Paint {
  self.fill
}

///|
/// Optional stroke style.
pub fn PathVisual::stroke(self : PathVisual) -> StrokeStyle? {
  self.stroke
}

///|
/// Returns a copy with updated `path`.
pub fn PathVisual::with_path(
  self : PathVisual,
  path : VectorPath,
) -> PathVisual {
  { ..self, path, }
}

///|
/// Returns a copy with updated `fill`.
pub fn PathVisual::with_fill(self : PathVisual, fill : Paint) -> PathVisual {
  { ..self, fill, }
}

///|
/// Returns a copy with updated `stroke`.
pub fn PathVisual::with_stroke(
  self : PathVisual,
  stroke : StrokeStyle?,
) -> PathVisual {
  { ..self, stroke, }
}

///|
/// Conservative four-sided non-negative stroke outset around the path's
/// geometry, matching `VectorPath::contains_stroke` open-path alignment
/// fallback semantics.
pub fn PathVisual::outset_edges(self : PathVisual) -> @math.Edges {
  match self.stroke {
    Some(s) =>
      if s.is_visible() {
        let out = s.effective_path_outset(self.path.has_closed_subpath())
        if out > 0.0 {
          @math.Edges::all(out)
        } else {
          @math.Edges::zero()
        }
      } else {
        @math.Edges::zero()
      }
    None => @math.Edges::zero()
  }
}

///|
/// Exact local-space ink bounding rectangle of this path's visible fill and
/// visible stroke (independent of any node layout box size, preserving negative
/// coordinates, miter tips, and 1D axis-aligned stroked segments).
pub fn PathVisual::local_ink_bounds(
  self : PathVisual,
  tolerance~ : Double = DEFAULT_FLATTEN_TOLERANCE,
) -> @math.Rect {
  let mut bounds = @math.Rect::empty()
  if self.fill.is_visible() {
    bounds = bounds.union(self.path.bounds())
  }
  match self.stroke {
    Some(s) =>
      if s.is_visible() {
        bounds = bounds.union(self.path.stroke_bounds(s, tolerance~))
      }
    None => ()
  }
  bounds
}

///|
/// Narrow-phase local point containment testing visible fill (respecting
/// `FillRule`) and/or visible stroke (respecting width, caps, joins, miter
/// limit, and alignment).
pub fn PathVisual::contains_local_point(
  self : PathVisual,
  pt : @math.Vec2,
  tolerance~ : Double = DEFAULT_FLATTEN_TOLERANCE,
) -> Bool {
  if self.fill.is_visible() && self.path.contains_fill(pt, tolerance~) {
    return true
  }
  match self.stroke {
    Some(s) => s.is_visible() && self.path.contains_stroke(pt, s, tolerance~)
    None => false
  }
}

///|
/// Discriminated union of all scene node visual primitives.
#derive(Eq, Hash, Debug)
pub(all) enum VisualKind {
  Container
  Box(BoxVisual)
  Path(PathVisual)
  TextRun(TextRunVisual)
  Image(ImageVisual)
}

///|
/// Complete immutable visual descriptor attached to a scene node: visual kind,
/// clamped opacity in `[0.0, 1.0]`, blend mode, local clip shape, and pointer
/// hit-testing policy.
#derive(Eq, Hash, Debug)
pub struct NodeVisual {
  priv kind : VisualKind
  priv opacity : Double
  priv blend_mode : BlendMode
  priv clip : ClipShape
  priv pointer_events : PointerEvents
}

///|
/// Constructs a `NodeVisual`, clamping `opacity` into `[0.0, 1.0]` with
/// non-finite values and `-0.0` sanitized to `0.0`.
pub fn NodeVisual::new(
  kind : VisualKind,
  opacity~ : Double = 1.0,
  blend_mode~ : BlendMode = BlendMode::Normal,
  clip~ : ClipShape = ClipShape::None,
  pointer_events~ : PointerEvents = PointerEvents::Auto,
) -> NodeVisual {
  { kind, opacity: clamp_unit(opacity), blend_mode, clip, pointer_events, }
}

///|
/// Convenience constructor for a `VisualKind::Container` node visual.
pub fn NodeVisual::container(
  opacity~ : Double = 1.0,
  blend_mode~ : BlendMode = BlendMode::Normal,
  clip~ : ClipShape = ClipShape::None,
  pointer_events~ : PointerEvents = PointerEvents::Auto,
) -> NodeVisual {
  NodeVisual::new(
    VisualKind::Container,
    opacity~,
    blend_mode~,
    clip~,
    pointer_events~,
  )
}

///|
/// Convenience constructor for a `VisualKind::Box` node visual.
pub fn NodeVisual::from_box(
  box_visual : BoxVisual,
  opacity~ : Double = 1.0,
  blend_mode~ : BlendMode = BlendMode::Normal,
  clip~ : ClipShape = ClipShape::None,
  pointer_events~ : PointerEvents = PointerEvents::Auto,
) -> NodeVisual {
  NodeVisual::new(
    VisualKind::Box(box_visual),
    opacity~,
    blend_mode~,
    clip~,
    pointer_events~,
  )
}

///|
/// Convenience constructor for a `VisualKind::Path` node visual.
pub fn NodeVisual::from_path(
  path_visual : PathVisual,
  opacity~ : Double = 1.0,
  blend_mode~ : BlendMode = BlendMode::Normal,
  clip~ : ClipShape = ClipShape::None,
  pointer_events~ : PointerEvents = PointerEvents::Auto,
) -> NodeVisual {
  NodeVisual::new(
    VisualKind::Path(path_visual),
    opacity~,
    blend_mode~,
    clip~,
    pointer_events~,
  )
}

///|
/// Convenience constructor for a `VisualKind::TextRun` node visual.
pub fn NodeVisual::from_text_run(
  text_visual : TextRunVisual,
  opacity~ : Double = 1.0,
  blend_mode~ : BlendMode = BlendMode::Normal,
  clip~ : ClipShape = ClipShape::None,
  pointer_events~ : PointerEvents = PointerEvents::Auto,
) -> NodeVisual {
  NodeVisual::new(
    VisualKind::TextRun(text_visual),
    opacity~,
    blend_mode~,
    clip~,
    pointer_events~,
  )
}

///|
/// Convenience constructor for a `VisualKind::Image` node visual.
pub fn NodeVisual::from_image(
  image_visual : ImageVisual,
  opacity~ : Double = 1.0,
  blend_mode~ : BlendMode = BlendMode::Normal,
  clip~ : ClipShape = ClipShape::None,
  pointer_events~ : PointerEvents = PointerEvents::Auto,
) -> NodeVisual {
  NodeVisual::new(
    VisualKind::Image(image_visual),
    opacity~,
    blend_mode~,
    clip~,
    pointer_events~,
  )
}

///|
/// Visual primitive variant.
pub fn NodeVisual::kind(self : NodeVisual) -> VisualKind {
  self.kind
}

///|
/// Clamped node opacity in `[0.0, 1.0]`.
pub fn NodeVisual::opacity(self : NodeVisual) -> Double {
  self.opacity
}

///|
/// Node compositing blend mode.
pub fn NodeVisual::blend_mode(self : NodeVisual) -> BlendMode {
  self.blend_mode
}

///|
/// Local-space clipping shape applied to descendants.
pub fn NodeVisual::clip(self : NodeVisual) -> ClipShape {
  self.clip
}

///|
/// Pointer hit-testing participation policy.
pub fn NodeVisual::pointer_events(self : NodeVisual) -> PointerEvents {
  self.pointer_events
}

///|
/// Returns `true` when `opacity <= 0.0`.
pub fn NodeVisual::is_transparent(self : NodeVisual) -> Bool {
  self.opacity <= 0.0
}

///|
/// Returns a copy with updated `kind`.
pub fn NodeVisual::with_kind(
  self : NodeVisual,
  kind : VisualKind,
) -> NodeVisual {
  { ..self, kind, }
}

///|
/// Returns a copy with clamped `opacity` in `[0.0, 1.0]`.
pub fn NodeVisual::with_opacity(
  self : NodeVisual,
  opacity : Double,
) -> NodeVisual {
  { ..self, opacity: clamp_unit(opacity), }
}

///|
/// Returns a copy with updated `blend_mode`.
pub fn NodeVisual::with_blend_mode(
  self : NodeVisual,
  blend_mode : BlendMode,
) -> NodeVisual {
  { ..self, blend_mode, }
}

///|
/// Returns a copy with updated `clip`.
pub fn NodeVisual::with_clip(self : NodeVisual, clip : ClipShape) -> NodeVisual {
  { ..self, clip, }
}

///|
/// Returns a copy with updated `pointer_events`.
pub fn NodeVisual::with_pointer_events(
  self : NodeVisual,
  pointer_events : PointerEvents,
) -> NodeVisual {
  { ..self, pointer_events, }
}

///|
/// Geometric four-sided non-negative ink outset of this visual's strokes and
/// drop shadows (not zeroed by `opacity`, for layout/debug queries).
pub fn NodeVisual::visual_outset(self : NodeVisual) -> @math.Edges {
  match self.kind {
    VisualKind::Container | VisualKind::TextRun(_) | VisualKind::Image(_) =>
      @math.Edges::zero()
    VisualKind::Box(bv) => bv.outset_edges()
    VisualKind::Path(pv) => pv.outset_edges()
  }
}

///|
/// Exact local-space ink bounding rectangle of this visual for `box_size`.
///
/// - Returns `Rect::empty()` when `opacity <= 0.0`.
/// - Intentionally NOT truncated by `self.clip` (`self.clip` clips child
///   content, while outer strokes and drop shadows render outside the box).
/// - For `VisualKind::Path`, bounds are independent of `box_size` and cover
///   free-form curves, negative coordinates, miter tips, and 1D axis-aligned
///   stroked segments.
pub fn NodeVisual::local_ink_bounds(
  self : NodeVisual,
  box_size : @math.Size,
) -> @math.Rect {
  if self.opacity <= 0.0 {
    return @math.Rect::empty()
  }
  match self.kind {
    VisualKind::Container => @math.Rect::empty()
    VisualKind::Box(bv) => bv.local_ink_bounds(box_size)
    VisualKind::Path(pv) => pv.local_ink_bounds()
    VisualKind::TextRun(tv) =>
      if tv.is_visible() {
        @math.Rect::from_origin_size(@math.Vec2::zero(), box_size)
      } else {
        @math.Rect::empty()
      }
    VisualKind::Image(iv) =>
      if iv.is_visible() {
        @math.Rect::from_origin_size(@math.Vec2::zero(), box_size)
      } else {
        @math.Rect::empty()
      }
  }
}
