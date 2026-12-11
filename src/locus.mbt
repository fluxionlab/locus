///|
pub type SceneNodeId = @math.SceneNodeId

///|
pub type Vec2 = @math.Vec2

///|
pub type Rect = @math.Rect

///|
pub type Color = @math.Color

///|
pub type Transform2D = @math.Transform2D

///|
pub type Paint = @primitive.Paint

///|
pub type TextRunPrimitive = @primitive.TextRunPrimitive

///|
pub type NodeVisual = @primitive.NodeVisual

///|
pub type SceneGraph = @scene.SceneGraph

///|
pub type RetainedDiagnostics = @scene.RetainedDiagnostics

///|
pub type DamageTracker = @spatial.DamageTracker

///|
pub type PointerEventKind = @input.PointerEventKind

///|
pub type HitTestResult = @input.HitTestResult

///|
pub type RenderOp = @display_list.RenderOp

///|
pub type DisplayListFrame = @display_list.DisplayListFrame

///|
pub fn new_scene(rt : @core.Runtime) -> SceneGraph {
  @scene.SceneGraph::new(rt)
}

///|
pub fn new_damage_tracker() -> DamageTracker {
  @spatial.DamageTracker::new()
}

///|
pub fn version() -> String {
  "0.1.0"
}
