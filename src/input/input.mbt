///|
#derive(Eq, Debug)
pub(all) enum MouseButton {
  None
  Primary
  Secondary
  Auxiliary
}

///|
#valtype
#derive(Eq, Debug)
pub(all) struct KeyModifiers {
  shift : Bool
  ctrl : Bool
  alt : Bool
  meta : Bool
}

///|
pub fn KeyModifiers::none() -> KeyModifiers {
  { shift: false, ctrl: false, alt: false, meta: false }
}

///|
#derive(Eq, Debug)
pub(all) enum PointerEventKind {
  Enter
  Leave
  Move
  Down
  Up
  Cancel
  Wheel(delta_x~ : Double, delta_y~ : Double)
}

///|
#derive(Eq, Debug)
pub(all) struct PointerEvent {
  kind : PointerEventKind
  pointer_id : Int32
  viewport_pos : @math.Vec2
  local_pos : @math.Vec2
  button : MouseButton
  click_count : Int32
  modifiers : KeyModifiers
}

///|
#derive(Eq, Debug)
pub struct HitTestEntry {
  node : @math.SceneNodeId
  local_point : @math.Vec2
}

///|
/// Front-to-back recursive geometric hit-testing honoring `visible`,
/// `W_self` inverse transform, `ClipGroup` rounded scissors (before child
/// scroll offset!), `RoundedRect` corner exclusion, and `PointerEvents`
/// (`BoxNone` passes through self while testing children; `BoxOnly` tests self
/// only). Returns the hit path from deepest target leaf up to `root`.
pub fn hit_test(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  viewport_point : @math.Vec2,
) -> Array[HitTestEntry] {
  if !scene.is_alive(node) {
    return []
  }
  let vis : @primitive.NodeVisual = match scene.visual(node) {
    Some(v) => v
    None => return []
  }
  if !vis.visible || !(vis.opacity > 0.0) || vis.pointer_events == None {
    return []
  }
  let rect = match scene.local_rect(node) {
    Some(r) => r
    None => return []
  }
  let inv_self = match scene.self_world_transform(node).inverse() {
    Some(inv) => inv
    None => return []
  }
  let local_pt = inv_self.transform_point(viewport_point)
  let local_box = @math.Rect::new(0.0, 0.0, rect.width, rect.height)
  match vis.kind {
    ClipGroup(radii~) =>
      if !@math.RoundedRect::new(local_box, radii).contains(local_pt) {
        return []
      }
    _ => ()
  }
  if vis.pointer_events != BoxOnly {
    let children = scene.children(node)
    // Test children in reverse draw order (front-to-back)
    let mut i = children.length() - 1
    while i >= 0 {
      let child_path = hit_test(scene, children[i], viewport_point)
      if !child_path.is_empty() {
        child_path.push({ node, local_point: local_pt })
        return child_path
      }
      i -= 1
    }
  }
  if vis.pointer_events == BoxNone {
    return []
  }
  let self_hit = match vis.kind {
    Group => false
    ClipGroup(radii~) | Box(radii~) =>
      @math.RoundedRect::new(local_box, radii).contains(local_pt)
    Text(..) | Path(_) => local_box.contains(local_pt)
  }
  if self_hit {
    [{ node, local_point: local_pt }]
  } else {
    []
  }
}
