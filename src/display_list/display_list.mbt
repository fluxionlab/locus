///|
/// Little-endian binary protocol magic `"FLOC"` (`0x434F4C46`) for single-FFI
/// `RenderOp` display list transport across Native GPU backends.
pub const DISPLAY_LIST_MAGIC : UInt = 0x434F4C46

///|
pub const DISPLAY_LIST_VERSION : Int32 = 1

///|
/// Exact 24-byte (8-byte-aligned) frame header carrying both `damage_count` and
/// `command_count` so C-FFI GPU hosts never misalign 64-bit coordinate payloads.
pub const DISPLAY_LIST_HEADER_BYTES : Int32 = 24

///|
#derive(Eq, Debug)
pub struct DisplayListWireHeader {
  magic : UInt
  version : Int32
  damage_count : Int32
  command_count : Int32
  byte_length : Int32
  flags : Int32
}

///|
pub fn DisplayListWireHeader::for_frame(
  frame : DisplayListFrame,
  byte_length : Int32,
  flags? : Int32 = 0,
) -> DisplayListWireHeader {
  {
    magic: DISPLAY_LIST_MAGIC,
    version: DISPLAY_LIST_VERSION,
    damage_count: frame.damage_rects.length(),
    command_count: frame.ops.length(),
    byte_length,
    flags,
  }
}

///|
/// Platform-agnostic 2D rendering command consumed by Web Canvas2D/WebGPU,
/// macOS/iOS Metal, Windows D3D12/Direct2D, and Android Vulkan drivers.
#derive(Eq, Debug)
pub(all) enum RenderOp {
  PushTransform(@math.Transform2D)
  PopTransform
  PushClip(@primitive.ClipShape)
  PopClip
  PushOpacityLayer(opacity~ : Double, bounds~ : @math.Rect)
  PopLayer
  DrawRoundedRect(
    rrect~ : @math.RoundedRect,
    fill~ : @primitive.Paint,
    stroke~ : @primitive.StrokeStyle?
  )
  DrawTextRun(
    rect~ : @math.Rect,
    baseline~ : Double,
    shaped_text_id~ : Int32,
    color~ : @math.Color
  )
}

///|
pub struct DisplayListFrame {
  damage_rects : Array[@math.Rect]
  ops : Array[RenderOp]
}

///|
fn append_node_ops(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  ops : Array[RenderOp],
) -> Unit {
  if !scene.is_alive(node) {
    return
  }
  let (rect, vis) = match (scene.local_rect(node), scene.visual(node)) {
    (Some(r), Some(v)) => (r, v)
    _ => return
  }
  if !vis.visible || !(vis.opacity > 0.0) {
    return
  }
  let local_box = @math.Rect::new(0.0, 0.0, rect.width, rect.height)
  ops.push(PushTransform(scene.self_world_transform(node)))
  let pushed_opacity = vis.opacity < 1.0
  if pushed_opacity {
    ops.push(PushOpacityLayer(opacity=vis.opacity, bounds=local_box))
  }
  let mut pushed_clip = false
  match vis.kind {
    Group => ()
    ClipGroup(radii~) => {
      let rrect = @math.RoundedRect::new(local_box, radii)
      if vis.fill != None || vis.stroke is Some(_) {
        ops.push(DrawRoundedRect(rrect~, fill=vis.fill, stroke=vis.stroke))
      }
      ops.push(PushClip(Rounded(rrect)))
      pushed_clip = true
    }
    Box(radii~) =>
      if !local_box.is_empty() && (vis.fill != None || vis.stroke is Some(_)) {
        ops.push(
          DrawRoundedRect(
            rrect=@math.RoundedRect::new(local_box, radii),
            fill=vis.fill,
            stroke=vis.stroke,
          ),
        )
      }
    Text(color~) => {
      let sid = scene.shaped_text_id(node).unwrap_or(0)
      if sid > 0 && !local_box.is_empty() {
        let base = scene.first_baseline(node).unwrap_or(0.0)
        ops.push(
          DrawTextRun(
            rect=local_box,
            baseline=base,
            shaped_text_id=sid,
            color~,
          ),
        )
      }
    }
    Path(_) => ()
  }
  let children = scene.children(node)
  if !children.is_empty() {
    ops.push(PopTransform)
    for i = 0; i < children.length(); i = i + 1 {
      append_node_ops(scene, children[i], ops)
    }
    ops.push(PushTransform(scene.self_world_transform(node)))
  }
  if pushed_clip {
    ops.push(PopClip)
  }
  if pushed_opacity {
    ops.push(PopLayer)
  }
  ops.push(PopTransform)
}

///|
/// Flushes frame damage from `scene` via `tracker` and emits `RenderOp`s only
/// when `damage_rects` is non-empty (static frames return empty `damage_rects`
/// and empty `ops` so L3/L4 skips GPU submission completely).
pub fn build_display_list(
  scene : @scene.SceneGraph,
  root : @math.SceneNodeId,
  tracker : @spatial.DamageTracker,
  viewport? : @math.Rect,
) -> DisplayListFrame {
  let damage_rects = tracker.sync_and_flush(scene, viewport?)
  let ops : Array[RenderOp] = []
  if !damage_rects.is_empty() {
    append_node_ops(scene, root, ops)
  }
  { damage_rects, ops }
}
