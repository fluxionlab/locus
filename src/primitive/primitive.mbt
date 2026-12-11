///|
#derive(Eq, Debug)
pub(all) enum Paint {
  None
  Solid(@math.Color)
}

///|
#derive(Eq, Debug)
pub(all) struct StrokeStyle {
  width : Double
  color : @math.Color
}

///|
pub fn StrokeStyle::new(width : Double, color : @math.Color) -> StrokeStyle {
  { width, color }
}

///|
#derive(Eq, Debug)
pub(all) struct BoxShadow {
  offset_x : Double
  offset_y : Double
  blur_radius : Double
  spread_radius : Double
  color : @math.Color
}

///|
#derive(Eq, Debug)
pub(all) enum ClipShape {
  Rect(@math.Rect)
  Rounded(@math.RoundedRect)
}

///|
pub fn ClipShape::contains(self : ClipShape, p : @math.Vec2) -> Bool {
  match self {
    Rect(r) => r.contains(p)
    Rounded(rr) => rr.contains(p)
  }
}

///|
#derive(Eq, Debug)
pub(all) enum PathCommand {
  MoveTo(@math.Vec2)
  LineTo(@math.Vec2)
  QuadTo(ctrl~ : @math.Vec2, to~ : @math.Vec2)
  CubicTo(ctrl1~ : @math.Vec2, ctrl2~ : @math.Vec2, to~ : @math.Vec2)
  Close
}

///|
#derive(Eq, Debug)
pub(all) enum PointerEvents {
  Auto
  None
  BoxNone
  BoxOnly
}

///|
/// Visual geometry kind defined in the node's own `[0, 0, width, height]` box
/// space. Note: `shaped_text_id` lives exclusively on `SceneSlot` (written via
/// `apply_layout_scalars` or `set_shaped_text`) so styling updates never cause
/// split-brain text handles.
#derive(Eq, Debug)
pub(all) enum VisualKind {
  Group
  ClipGroup(radii~ : @math.CornerRadii)
  Box(radii~ : @math.CornerRadii)
  Path(Array[PathCommand])
  Text(color~ : @math.Color)
}

///|
#derive(Eq, Debug)
pub(all) struct NodeVisual {
  kind : VisualKind
  fill : Paint
  stroke : StrokeStyle?
  shadows : Array[BoxShadow]
  opacity : Double
  visible : Bool
  z_index : Int32
  pointer_events : PointerEvents
}

///|
pub fn NodeVisual::default_box(
  fill : Paint,
  radii? : @math.CornerRadii = @math.CornerRadii::zero(),
) -> NodeVisual {
  {
    kind: Box(radii~),
    fill,
    stroke: None,
    shadows: [],
    opacity: 1.0,
    visible: true,
    z_index: 0,
    pointer_events: Auto,
  }
}

///|
/// Computes visual ink expansion outside `[0, 0, width, height]` caused by
/// stroke width and outer box shadows so damage tracking never leaves shadow
/// smears on move/unmount.
pub fn NodeVisual::visual_outset(self : NodeVisual) -> @math.Edges {
  let stroke_pad = match self.stroke {
    Some(s) => if s.width > 0.0 { s.width } else { 0.0 }
    None => 0.0
  }
  let mut top = stroke_pad
  let mut right = stroke_pad
  let mut bottom = stroke_pad
  let mut left = stroke_pad
  for i = 0; i < self.shadows.length(); i = i + 1 {
    let sh = self.shadows[i]
    let blur = if sh.blur_radius > 0.0 { sh.blur_radius * 3.0 } else { 0.0 }
    let ext = blur + sh.spread_radius + stroke_pad
    let st = ext - sh.offset_y
    let sr = ext + sh.offset_x
    let sb = ext + sh.offset_y
    let sl = ext - sh.offset_x
    if st > top {
      top = st
    }
    if sr > right {
      right = sr
    }
    if sb > bottom {
      bottom = sb
    }
    if sl > left {
      left = sl
    }
  }
  { top, right, bottom, left }
}
