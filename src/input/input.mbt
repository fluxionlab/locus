///|
#derive(Eq, Debug)
pub(all) enum PointerEventKind {
  Enter
  Leave
  Move
  Down
  Up
  Wheel(delta_x~ : Double, delta_y~ : Double)
}

///|
#derive(Eq, Debug)
pub struct HitTestResult {
  target : @math.SceneNodeId
  local_point : @math.Vec2
}

///|
pub fn hit_test_single(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  point : @math.Vec2,
  _damage : @spatial.DamageTracker,
) -> HitTestResult? {
  match (scene.local_rect(node), scene.visual(node)) {
    (Some(rect), Some(vis)) =>
      match vis.pointer_events {
        @primitive.None => None
        _ =>
          if rect.contains(point) {
            Some({ target: node, local_point: point })
          } else {
            None
          }
      }
    _ => None
  }
}
