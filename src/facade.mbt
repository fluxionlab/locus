///|
pub using @math {
  type Color,
  type CornerRadii,
  type Edges,
  type GenArena,
  type Rect,
  type RoundedRect,
  type SceneNodeId,
  type Size,
  type Transform2D,
  type Vec2,
}

///|
pub using @primitive {
  type BlendMode,
  type BoxShadow,
  type BoxVisual,
  type ClipShape,
  type FillRule,
  type FlattenedSubpath,
  type GradientStop,
  type ImageFit,
  type ImageId,
  type ImageVisual,
  type LinearGradient,
  type NodeVisual,
  type Paint,
  type PathCommand,
  type PathVisual,
  type PointerEvents,
  type RadialGradient,
  type ShapedTextId,
  type StrokeAlignment,
  type StrokeCap,
  type StrokeJoin,
  type StrokeStyle,
  type TextDecoration,
  type TextRunVisual,
  type VectorPath,
  type VectorPathBuilder,
  type VisualKind,
}

///|
pub using @spatial {type DamageConfig, type DamageTracker, type SpatialIndex}

///|
pub using @scene {
  type LayoutUpdate,
  type RetainedDiagnostics,
  type SceneGraph,
  BASE_PLANE,
}

///|
pub using @input {
  type DispatchResult,
  type HitTestEntry,
  type HitTestOptions,
  type HitTestResult,
  type KeyModifiers,
  type ListenerHandle,
  type MouseButton,
  type PointerEvent,
  type PointerEventContext,
  type PointerEventKind,
  type PointerInput,
  type PointerRouter,
  type RouterDiagnostics,
  hit_test,
  hit_test_all,
  hit_test_all_subtree,
  hit_test_plane,
  hit_test_plane_all,
  hit_test_plane_with_stats,
  hit_test_plane_xy,
  hit_test_plane_xy_all,
  hit_test_plane_xy_with_stats,
  hit_test_subtree,
  hit_test_subtree_with_stats,
  hit_test_subtree_xy,
  hit_test_subtree_xy_with_stats,
  hit_test_with_stats,
  hit_test_xy,
  hit_test_xy_all,
  hit_test_xy_all_subtree,
  hit_test_xy_with_stats,
}

///|
pub using @display_list {
  type BuildStats,
  type DisplayFrame,
  type DisplayListConfig,
  type RenderOp,
  type StackBalanceError,
  type StackKind,
  type WireEncoder,
  type WireError,
  type WireHeader,
  type WireRecordSpan,
  build_display_list,
  build_display_list_for_plane,
  build_display_list_with_stats,
  build_display_list_with_stats_for_plane,
  decode_frame,
  decode_frame_view,
  encode_frame,
  inspect_wire_layout,
  validate_frame_view,
  validate_stack_balance,
  WIRE_ALIGNMENT,
  WIRE_FLAG_PIXEL_SNAPPED,
  WIRE_HEADER_BYTES,
  WIRE_MAGIC,
  WIRE_RECT_BYTES,
  WIRE_VERSION,
}

///|
/// Creates a retained `SceneGraph` bound to `rt` with optional damage config.
pub fn scene_graph(
  rt : @core.Runtime,
  damage_config? : DamageConfig,
) -> SceneGraph {
  SceneGraph::new(rt, damage_config?)
}

///|
/// Creates a `PointerRouter` bound to `rt` for hit-test event dispatch,
/// LCA hover tracking, and pointer capture.
pub fn pointer_router(rt : @core.Runtime) -> PointerRouter {
  PointerRouter::new(rt)
}

///|
/// Creates a reusable 8-byte aligned `WireEncoder` with optional initial byte capacity.
pub fn wire_encoder(capacity? : Int32) -> WireEncoder {
  WireEncoder::new(capacity?)
}

///|
/// Flushes dirty regions and builds a `DisplayFrame`. The host clips to their
/// union, clears it, replays the ops and presents even when only damage remains.
/// Use `DisplayFrame::is_noop` to skip idle frames.
pub fn render_frame(
  scene : SceneGraph,
  viewport? : Rect,
  config? : DisplayListConfig,
) -> DisplayFrame {
  let damage = scene.flush_frame(viewport?)
  build_display_list(scene, damage, config?)
}

///|
/// Flushes dirty scene regions and builds a damage-culled `DisplayFrame`
/// together with traversal and culling `BuildStats`.
pub fn render_frame_with_stats(
  scene : SceneGraph,
  viewport? : Rect,
  config? : DisplayListConfig,
) -> (DisplayFrame, BuildStats) {
  let damage = scene.flush_frame(viewport?)
  build_display_list_with_stats(scene, damage, config?)
}

///|
/// Flushes dirty scene regions, builds a damage-culled `DisplayFrame`, and
/// encodes it into an 8-byte naturally aligned binary wire buffer.
/// A nonzero damage count requires clearing and presentation even with zero
/// commands. Only skip a frame when both counts are zero.
///
/// Reuses `encoder` when provided; otherwise allocates a fresh one-shot buffer.
pub fn render_frame_wire(
  scene : SceneGraph,
  viewport? : Rect,
  config? : DisplayListConfig,
  encoder? : WireEncoder,
) -> Bytes {
  let frame = render_frame(scene, viewport?, config?)
  match encoder {
    Some(enc) => enc.encode(frame)
    None => encode_frame(frame)
  }
}

///|
/// Flushes dirty scene regions, builds a damage-culled `DisplayFrame`, and
/// encodes it into an 8-byte naturally aligned zero-copy `ArrayView[Byte]`
/// backed by `encoder`'s reusable buffer (or a fresh buffer if omitted).
///
/// The returned view is valid until the next `encode_view`, `encode`, or
/// `reset` call on `encoder`.
pub fn render_frame_wire_view(
  scene : SceneGraph,
  viewport? : Rect,
  config? : DisplayListConfig,
  encoder? : WireEncoder,
) -> ArrayView[Byte] {
  let frame = render_frame(scene, viewport?, config?)
  match encoder {
    Some(enc) => enc.encode_view(frame)
    None => WireEncoder::new().encode_view(frame)
  }
}
