///|
#derive(Eq, Debug)
pub(all) enum Paint {
  None
  Solid(@math.Color)
}

///|
#derive(Eq, Debug)
pub(all) enum PointerEvents {
  Auto
  None
  BoxNone
}

///|
/// Text run primitive consuming the `shaped_text_id : Int32` produced during
/// `@layout` intrinsic measurement so paragraphs are never shaped twice.
#derive(Eq, Debug)
pub struct TextRunPrimitive {
  shaped_text_id : Int32
  color : @math.Color
}

///|
pub fn TextRunPrimitive::new(
  shaped_text_id : Int32,
  color : @math.Color,
) -> TextRunPrimitive {
  { shaped_text_id, color }
}

///|
#derive(Eq, Debug)
pub(all) enum VisualKind {
  Group
  ClipRect
  Box(corner_radius~ : Double)
  TextRun(TextRunPrimitive)
}

///|
#derive(Eq, Debug)
pub struct NodeVisual {
  kind : VisualKind
  fill : Paint
  opacity : Double
  pointer_events : PointerEvents
}

///|
pub fn NodeVisual::default_box(fill : Paint) -> NodeVisual {
  {
    kind: Box(corner_radius=0.0),
    fill,
    opacity: 1.0,
    pointer_events: Auto,
  }
}
