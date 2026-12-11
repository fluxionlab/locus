///|
/// Little-endian binary protocol magic `"FLOC"` (`0x434F4C46`) for single-FFI
/// `RenderOp` display list transport across Native GPU backends.
pub const DISPLAY_LIST_MAGIC : UInt = 0x434F4C46

///|
pub const DISPLAY_LIST_VERSION : Int32 = 1

///|
/// Platform-agnostic 2D rendering command consumed by Web Canvas2D/WebGPU,
/// macOS/iOS Metal, Windows D3D12/Direct2D, and Android Vulkan drivers.
#derive(Eq, Debug)
pub(all) enum RenderOp {
  PushClip(@math.Rect)
  PopClip
  DrawRect(rect~ : @math.Rect, color~ : @math.Color, corner_radius~ : Double)
  DrawTextRun(origin~ : @math.Vec2, run~ : @primitive.TextRunPrimitive)
}

///|
pub struct DisplayListFrame {
  damage : @math.Rect?
  ops : Array[RenderOp]
}

///|
pub fn encode_single_node_preview(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  tracker : @spatial.DamageTracker,
) -> DisplayListFrame {
  let ops : Array[RenderOp] = []
  match (scene.local_rect(node), scene.visual(node)) {
    (Some(rect), Some(vis)) =>
      match (vis.kind, vis.fill) {
        (Box(corner_radius~), Solid(color)) =>
          ops.push(DrawRect(rect~, color~, corner_radius~))
        _ => ()
      }
    _ => ()
  }
  { damage: tracker.flush_merged(), ops }
}
