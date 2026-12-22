///|
fn sanitize_opacity(value : Double) -> Double {
  if value.is_nan() || value <= 0.0 {
    0.0
  } else if value >= 1.0 {
    1.0
  } else {
    value
  }
}

///|
fn sanitize_baseline(baseline : Double?) -> Double? {
  match baseline {
    None => None
    Some(value) =>
      if value.is_nan() || value.is_inf() {
        None
      } else if value == 0.0 {
        Some(0.0)
      } else {
        Some(value)
      }
  }
}

///|
fn sanitize_pixel_snap_scale(scale : Double?) -> Double? {
  match scale {
    None => None
    Some(s) => if !s.is_finite() || s <= 0.0 { None } else { Some(s) }
  }
}

///|
fn filter_non_empty_rects(rects : Array[@math.Rect]) -> Array[@math.Rect] {
  let out : Array[@math.Rect] = []
  for i = 0; i < rects.length(); i = i + 1 {
    let r = rects[i]
    if !r.is_empty() {
      out.push(r)
    }
  }
  out
}

///|
/// State-stack domain tags checked by `validate_stack_balance`.
#derive(Eq, Debug)
pub(all) enum StackKind {
  Transform
  Clip
  OpacityLayer
}

///|
/// Structural violation detected while validating LIFO pairing of `Push*` and
/// `Pop*` instructions in a display list.
#derive(Eq, Debug)
pub(all) enum StackBalanceError {
  Underflow(op_index~ : Int32, found~ : StackKind)
  MismatchedPop(op_index~ : Int32, expected~ : StackKind, found~ : StackKind)
  Unclosed(remaining~ : Array[StackKind])
}

///|
/// Platform-agnostic 2D state-stack and primitive drawing instruction algebra.
///
/// Declared as a read-only `pub enum` so external consumers can pattern-match
/// all 17 variants directly with zero overhead while construction is gated
/// through the `RenderOp::*` smart constructors (preventing `NaN`, `±Infinity`,
/// `-0.0`, or out-of-range opacity from entering any `Eq`-deriving frame).
#derive(Eq, Debug)
pub enum RenderOp {
  PushTransform(@math.Transform2D)
  PopTransform
  PushClipRect(@math.Rect)
  PushClipRoundedRect(@math.RoundedRect)
  PushClipPath(@primitive.VectorPath)
  PopClip
  PushOpacityLayer(
    opacity~ : Double,
    bounds~ : @math.Rect,
    blend_mode~ : @primitive.BlendMode
  )
  PopOpacityLayer
  DrawRectFill(@math.Rect, @primitive.Paint)
  DrawRectStroke(@math.Rect, @primitive.StrokeStyle)
  DrawRoundedRectFill(@math.RoundedRect, @primitive.Paint)
  DrawRoundedRectStroke(@math.RoundedRect, @primitive.StrokeStyle)
  DrawBoxShadow(@math.RoundedRect, @primitive.BoxShadow)
  DrawPathFill(@primitive.VectorPath, @primitive.Paint)
  DrawPathStroke(@primitive.VectorPath, @primitive.StrokeStyle)
  DrawTextRun(
    shaped_text~ : @primitive.ShapedTextId,
    bounds~ : @math.Rect,
    baseline~ : Double?,
    style~ : @primitive.TextRunVisual
  )
  DrawImage(
    image~ : @primitive.ImageId,
    dest_rect~ : @math.Rect,
    source_rect~ : @math.Rect?,
    fit~ : @primitive.ImageFit,
    radii~ : @math.CornerRadii
  )
}

///|
/// Smart constructor for `RenderOp::PushTransform`.
pub fn RenderOp::push_transform(transform : @math.Transform2D) -> RenderOp {
  RenderOp::PushTransform(transform)
}

///|
/// Smart constructor for `RenderOp::PopTransform`.
pub fn RenderOp::pop_transform() -> RenderOp {
  RenderOp::PopTransform
}

///|
/// Smart constructor for `RenderOp::PushClipRect`.
pub fn RenderOp::push_clip_rect(rect : @math.Rect) -> RenderOp {
  RenderOp::PushClipRect(rect)
}

///|
/// Smart constructor for `RenderOp::PushClipRoundedRect`.
pub fn RenderOp::push_clip_rounded_rect(rrect : @math.RoundedRect) -> RenderOp {
  RenderOp::PushClipRoundedRect(rrect)
}

///|
/// Smart constructor for `RenderOp::PushClipPath`.
pub fn RenderOp::push_clip_path(path : @primitive.VectorPath) -> RenderOp {
  RenderOp::PushClipPath(path)
}

///|
/// Smart constructor for `RenderOp::PopClip`.
pub fn RenderOp::pop_clip() -> RenderOp {
  RenderOp::PopClip
}

///|
/// Smart constructor for `RenderOp::PushOpacityLayer`, clamping `opacity` into
/// `[0.0, 1.0]` and canonicalizing `NaN`, `-Infinity`, and `-0.0` to `0.0`.
pub fn RenderOp::push_opacity_layer(
  opacity : Double,
  bounds : @math.Rect,
  blend_mode~ : @primitive.BlendMode = @primitive.BlendMode::Normal,
) -> RenderOp {
  RenderOp::PushOpacityLayer(
    opacity=sanitize_opacity(opacity),
    bounds~,
    blend_mode~,
  )
}

///|
/// Smart constructor for `RenderOp::PopOpacityLayer`.
pub fn RenderOp::pop_opacity_layer() -> RenderOp {
  RenderOp::PopOpacityLayer
}

///|
/// Smart constructor for `RenderOp::DrawRectFill`.
pub fn RenderOp::draw_rect_fill(
  rect : @math.Rect,
  paint : @primitive.Paint,
) -> RenderOp {
  RenderOp::DrawRectFill(rect, paint)
}

///|
/// Smart constructor for `RenderOp::DrawRectStroke`.
pub fn RenderOp::draw_rect_stroke(
  rect : @math.Rect,
  stroke : @primitive.StrokeStyle,
) -> RenderOp {
  RenderOp::DrawRectStroke(rect, stroke)
}

///|
/// Smart constructor for `RenderOp::DrawRoundedRectFill`.
pub fn RenderOp::draw_rounded_rect_fill(
  rrect : @math.RoundedRect,
  paint : @primitive.Paint,
) -> RenderOp {
  RenderOp::DrawRoundedRectFill(rrect, paint)
}

///|
/// Smart constructor for `RenderOp::DrawRoundedRectStroke`.
pub fn RenderOp::draw_rounded_rect_stroke(
  rrect : @math.RoundedRect,
  stroke : @primitive.StrokeStyle,
) -> RenderOp {
  RenderOp::DrawRoundedRectStroke(rrect, stroke)
}

///|
/// Smart constructor for `RenderOp::DrawBoxShadow`.
pub fn RenderOp::draw_box_shadow(
  rrect : @math.RoundedRect,
  shadow : @primitive.BoxShadow,
) -> RenderOp {
  RenderOp::DrawBoxShadow(rrect, shadow)
}

///|
/// Smart constructor for `RenderOp::DrawPathFill`.
pub fn RenderOp::draw_path_fill(
  path : @primitive.VectorPath,
  paint : @primitive.Paint,
) -> RenderOp {
  RenderOp::DrawPathFill(path, paint)
}

///|
/// Smart constructor for `RenderOp::DrawPathStroke`.
pub fn RenderOp::draw_path_stroke(
  path : @primitive.VectorPath,
  stroke : @primitive.StrokeStyle,
) -> RenderOp {
  RenderOp::DrawPathStroke(path, stroke)
}

///|
/// Smart constructor for `RenderOp::DrawTextRun`, sanitizing non-finite
/// `baseline` to `None` and canonicalizing `-0.0` to `0.0`.
pub fn RenderOp::draw_text_run(
  shaped_text : @primitive.ShapedTextId,
  bounds : @math.Rect,
  style : @primitive.TextRunVisual,
  baseline~ : Double? = None,
) -> RenderOp {
  RenderOp::DrawTextRun(
    shaped_text~,
    bounds~,
    baseline=sanitize_baseline(baseline),
    style~,
  )
}

///|
/// Smart constructor for `RenderOp::DrawImage`.
pub fn RenderOp::draw_image(
  image : @primitive.ImageId,
  dest_rect : @math.Rect,
  source_rect~ : @math.Rect? = None,
  fit~ : @primitive.ImageFit = @primitive.ImageFit::Fill,
  radii~ : @math.CornerRadii = @math.CornerRadii::zero(),
) -> RenderOp {
  RenderOp::DrawImage(image~, dest_rect~, source_rect~, fit~, radii~)
}

///|
/// Configuration options for display-list construction.
#derive(Eq, Debug)
pub struct DisplayListConfig {
  priv pixel_snap_scale : Double?
  priv plane : Int32?
}

///|
/// Default display-list configuration (no pixel-grid snapping, all render planes).
pub fn DisplayListConfig::default() -> DisplayListConfig {
  { pixel_snap_scale: None, plane: None }
}

///|
/// Constructs a `DisplayListConfig`, normalizing non-finite or non-positive
/// `pixel_snap_scale` values to `None`.
pub fn DisplayListConfig::new(
  pixel_snap_scale~ : Double? = None,
  plane~ : Int32? = None,
) -> DisplayListConfig {
  { pixel_snap_scale: sanitize_pixel_snap_scale(pixel_snap_scale), plane }
}

///|
/// Constructs a `DisplayListConfig` enabling cumulative edge pixel snapping at
/// `scale` (non-finite or non-positive scales normalize to `None`).
pub fn DisplayListConfig::with_pixel_snap(scale : Double) -> DisplayListConfig {
  { pixel_snap_scale: sanitize_pixel_snap_scale(Some(scale)), plane: None }
}

///|
/// Returns a copy of `self` with its render plane filter set to `plane`
/// (`None` renders all planes; `Some(p)` renders only nodes on plane `p`).
pub fn DisplayListConfig::with_plane(
  self : DisplayListConfig,
  plane : Int32?,
) -> DisplayListConfig {
  { pixel_snap_scale: self.pixel_snap_scale, plane }
}

///|
/// Optional physical pixel scale factor used for cumulative edge snapping.
pub fn DisplayListConfig::pixel_snap_scale(
  self : DisplayListConfig,
) -> Double? {
  self.pixel_snap_scale
}

///|
/// Optional render plane filter (`None` traverses all render planes).
pub fn DisplayListConfig::plane(self : DisplayListConfig) -> Int32? {
  self.plane
}

///|
/// Traversal diagnostics separated from `DisplayFrame` so `DisplayFrame` stays
/// 1:1 isomorphic with the 24-byte-header wire protocol.
#derive(Eq, Debug)
pub struct BuildStats {
  priv visited_nodes : Int32
  priv culled_subtrees : Int32
}

///|
/// Zeroed traversal statistics (returned for static frames).
pub fn BuildStats::zero() -> BuildStats {
  { visited_nodes: 0, culled_subtrees: 0 }
}

///|
/// Number of scene nodes that passed render-plane, visibility, and damage-rect
/// gating.
pub fn BuildStats::visited_nodes(self : BuildStats) -> Int32 {
  self.visited_nodes
}

///|
/// Number of subtrees pruned by render-plane, visibility, opacity, damage-rect,
/// singular transform, or empty-clip gating.
pub fn BuildStats::culled_subtrees(self : BuildStats) -> Int32 {
  self.culled_subtrees
}

///|
/// Pure serializable display frame containing canonical non-empty damage
/// rectangles, platform-agnostic `RenderOp` instructions, and pixel-snap flag.
#derive(Eq, Debug)
pub struct DisplayFrame {
  priv damage_rects : Array[@math.Rect]
  priv ops : Array[RenderOp]
  priv pixel_snapped : Bool
}

///|
/// Canonical empty static frame (`0` damage rects, `0` ops, `pixel_snapped = false`).
pub fn DisplayFrame::empty() -> DisplayFrame {
  { damage_rects: [], ops: [], pixel_snapped: false }
}

///|
/// Constructs a `DisplayFrame` from parts, filtering out empty damage
/// rectangles and defensively copying `ops`.
pub fn DisplayFrame::from_parts(
  damage_rects : Array[@math.Rect],
  ops : Array[RenderOp],
  pixel_snapped~ : Bool = false,
) -> DisplayFrame {
  {
    damage_rects: filter_non_empty_rects(damage_rects),
    ops: ops.copy(),
    pixel_snapped,
  }
}

///|
/// Returns a defensive copy of the canonical non-empty damage rectangles.
pub fn DisplayFrame::damage_rects(self : DisplayFrame) -> Array[@math.Rect] {
  self.damage_rects.copy()
}

///|
/// Zero-copy indexed access to a damage rectangle.
pub fn DisplayFrame::damage_rect_at(
  self : DisplayFrame,
  index : Int32,
) -> @math.Rect? {
  if index < 0 || index >= self.damage_rects.length() {
    None
  } else {
    Some(self.damage_rects[index])
  }
}

///|
/// Number of non-empty damage rectangles in this frame.
pub fn DisplayFrame::damage_rect_count(self : DisplayFrame) -> Int32 {
  self.damage_rects.length()
}

///|
/// Returns a defensive copy of the render instructions.
pub fn DisplayFrame::ops(self : DisplayFrame) -> Array[RenderOp] {
  self.ops.copy()
}

///|
/// Zero-copy indexed access to a render instruction.
pub fn DisplayFrame::op_at(self : DisplayFrame, index : Int32) -> RenderOp? {
  if index < 0 || index >= self.ops.length() {
    None
  } else {
    Some(self.ops[index])
  }
}

///|
/// Number of render instructions in this frame.
pub fn DisplayFrame::op_count(self : DisplayFrame) -> Int32 {
  self.ops.length()
}

///|
/// Returns `true` when the frame contains zero render instructions, even if
/// old pixels must be cleared. Use `is_noop()` to decide whether to skip a frame.
pub fn DisplayFrame::is_empty(self : DisplayFrame) -> Bool {
  self.ops.is_empty()
}

///|
/// Returns whether the host must update any damaged pixels. Clip to the union
/// of these rectangles, clear it, replay the ops within the clip and present,
/// even when removing the last primitive left zero ops.
pub fn DisplayFrame::has_damage(self : DisplayFrame) -> Bool {
  !self.damage_rects.is_empty()
}

///|
/// Returns whether the frame contains any render instructions.
pub fn DisplayFrame::has_ops(self : DisplayFrame) -> Bool {
  !self.ops.is_empty()
}

///|
/// Only a frame with neither damage nor render instructions needs no update.
pub fn DisplayFrame::is_noop(self : DisplayFrame) -> Bool {
  !self.has_damage() && !self.has_ops()
}

///|
/// Returns `true` when cumulative pixel-grid snapping was enabled for this frame.
pub fn DisplayFrame::is_pixel_snapped(self : DisplayFrame) -> Bool {
  self.pixel_snapped
}

///|
/// Returns `true` iff all `Push*` and `Pop*` instructions in `self` are
/// strictly LIFO-balanced.
pub fn DisplayFrame::is_stack_balanced(self : DisplayFrame) -> Bool {
  match validate_stack_balance(self.ops) {
    Ok(_) => true
    Err(_) => false
  }
}

///|
fn check_pop(
  stack : Array[StackKind],
  op_index : Int32,
  found : StackKind,
) -> Result[Unit, StackBalanceError] {
  match stack.pop() {
    None => Err(StackBalanceError::Underflow(op_index~, found~))
    Some(expected) =>
      if expected == found {
        Ok(())
      } else {
        Err(StackBalanceError::MismatchedPop(op_index~, expected~, found~))
      }
  }
}

///|
/// Validates strict LIFO pairing of all `PushTransform`/`PopTransform`,
/// `PushClip*`/`PopClip`, and `PushOpacityLayer`/`PopOpacityLayer` ops.
///
/// Detects stack underflow, cross-nested mismatches (e.g. `PushTransform` ->
/// `PushClip` -> `PopTransform`), and unclosed frames at end-of-stream.
pub fn validate_stack_balance(
  ops : Array[RenderOp],
) -> Result[Unit, StackBalanceError] {
  let stack : Array[StackKind] = []
  for i = 0; i < ops.length(); i = i + 1 {
    match ops[i] {
      RenderOp::PushTransform(_) => stack.push(StackKind::Transform)
      RenderOp::PopTransform =>
        match check_pop(stack, i, StackKind::Transform) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
      RenderOp::PushClipRect(_)
      | RenderOp::PushClipRoundedRect(_)
      | RenderOp::PushClipPath(_) => stack.push(StackKind::Clip)
      RenderOp::PopClip =>
        match check_pop(stack, i, StackKind::Clip) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
      RenderOp::PushOpacityLayer(..) => stack.push(StackKind::OpacityLayer)
      RenderOp::PopOpacityLayer =>
        match check_pop(stack, i, StackKind::OpacityLayer) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
      RenderOp::DrawRectFill(_, _)
      | RenderOp::DrawRectStroke(_, _)
      | RenderOp::DrawRoundedRectFill(_, _)
      | RenderOp::DrawRoundedRectStroke(_, _)
      | RenderOp::DrawBoxShadow(_, _)
      | RenderOp::DrawPathFill(_, _)
      | RenderOp::DrawPathStroke(_, _)
      | RenderOp::DrawTextRun(..)
      | RenderOp::DrawImage(..) => ()
    }
  }
  if stack.is_empty() {
    Ok(())
  } else {
    Err(StackBalanceError::Unclosed(remaining=stack))
  }
}
