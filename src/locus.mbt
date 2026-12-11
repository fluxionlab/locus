///|
pub type SceneNodeId = @math.SceneNodeId

///|
pub type Vec2 = @math.Vec2

///|
pub type Edges = @math.Edges

///|
pub type Rect = @math.Rect

///|
pub type CornerRadii = @math.CornerRadii

///|
pub type RoundedRect = @math.RoundedRect

///|
pub type Color = @math.Color

///|
pub type Transform2D = @math.Transform2D

///|
pub type Paint = @primitive.Paint

///|
pub type StrokeStyle = @primitive.StrokeStyle

///|
pub type BoxShadow = @primitive.BoxShadow

///|
pub type ClipShape = @primitive.ClipShape

///|
pub type PathCommand = @primitive.PathCommand

///|
pub type PointerEvents = @primitive.PointerEvents

///|
pub type VisualKind = @primitive.VisualKind

///|
pub type NodeVisual = @primitive.NodeVisual

///|
pub type SceneGraph = @scene.SceneGraph

///|
pub type RetainedDiagnostics = @scene.RetainedDiagnostics

///|
pub type DamageTracker = @spatial.DamageTracker

///|
pub type MouseButton = @input.MouseButton

///|
pub type KeyModifiers = @input.KeyModifiers

///|
pub type PointerEventKind = @input.PointerEventKind

///|
pub type PointerEvent = @input.PointerEvent

///|
pub type HitTestEntry = @input.HitTestEntry

///|
pub type DisplayListWireHeader = @display_list.DisplayListWireHeader

///|
pub type RenderOp = @display_list.RenderOp

///|
pub type DisplayListFrame = @display_list.DisplayListFrame

///|
pub fn new_scene(rt : @core.Runtime) -> SceneGraph {
  @scene.SceneGraph::new(rt)
}

///|
pub fn new_damage_tracker(merge_slop_area~ : Double = 256.0) -> DamageTracker {
  @spatial.DamageTracker::new(merge_slop_area~)
}

///|
pub fn hit_test(
  scene : SceneGraph,
  root : SceneNodeId,
  viewport_point : Vec2,
) -> Array[HitTestEntry] {
  @input.hit_test(scene, root, viewport_point)
}

///|
pub fn build_display_list(
  scene : SceneGraph,
  root : SceneNodeId,
  tracker : DamageTracker,
  viewport? : Rect,
) -> DisplayListFrame {
  @display_list.build_display_list(scene, root, tracker, viewport?)
}

///|
pub fn version() -> String {
  "0.1.0"
}
