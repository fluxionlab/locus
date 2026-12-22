///|
/// Default base rendering plane (`0`), inherited by `root()` and all nodes
/// without an explicit plane override.
pub const BASE_PLANE : Int32 = 0

///|
const PLANE_MASK_OVERFLOW : UInt64 = 1UL << 63

///|
const DIRTY_NONE : Int32 = 0

///|
const DIRTY_TRANSFORM : Int32 = 1 << 0

///|
const DIRTY_CHILDREN_TRANSFORM : Int32 = 1 << 1

///|
const DIRTY_CLIP : Int32 = 1 << 2

///|
const DIRTY_VISIBLE : Int32 = 1 << 3

///|
const DIRTY_VISUAL : Int32 = 1 << 4

///|
const DIRTY_COMPOSITE : Int32 = 1 << 5

///|
const DIRTY_ORDER : Int32 = 1 << 6

///|
const DIRTY_SUBTREE_BOUNDS : Int32 = 1 << 7

///|
const DIRTY_SUBTREE_SHRINK : Int32 = 1 << 8

///|
const DIRTY_PLANE : Int32 = 1 << 9

///|
const DIRTY_SUBTREE_PLANES : Int32 = 1 << 10

///|
const DIRTY_KINEMATIC_MASK : Int32 = DIRTY_TRANSFORM |
  DIRTY_CHILDREN_TRANSFORM |
  DIRTY_CLIP |
  DIRTY_VISIBLE |
  DIRTY_VISUAL |
  DIRTY_PLANE

///|
fn plane_bit(plane : Int32) -> UInt64 {
  if plane >= 0 && plane < 63 {
    1UL << plane
  } else {
    PLANE_MASK_OVERFLOW
  }
}

///|
fn single_non_overflow_plane(mask : UInt64) -> Int32? {
  if mask == 0UL || (mask & PLANE_MASK_OVERFLOW) != 0UL {
    return None
  }
  if (mask & (mask - 1UL)) != 0UL {
    return None
  }
  let mut p : Int32 = 0
  let mut m = mask
  while (m & 1UL) == 0UL {
    m = m >> 1
    p = p + 1
  }
  Some(p)
}

///|
/// Retained-mode leak diagnostics for `SceneGraph`.
///
/// Counts non-root nodes, bindings and distinct shaped-text IDs held by this
/// graph (including its root) or waiting for the host to drain them.
#derive(Eq, Debug)
pub struct RetainedDiagnostics {
  active_nodes : Int32
  active_value_bindings : Int32
  active_list_bindings : Int32
  active_shaped_texts : Int32
  pending_retired_shaped_texts : Int32
}

///|
/// Returns `true` when zero user nodes and zero reactive bindings remain live.
/// The root may still hold text and retirements may still await delivery.
pub fn RetainedDiagnostics::is_clean(self : RetainedDiagnostics) -> Bool {
  self.active_nodes == 0 &&
  self.active_value_bindings == 0 &&
  self.active_list_bindings == 0
}

///|
/// Also requires all text references to be released and all retirements drained.
pub fn RetainedDiagnostics::is_strictly_clean(
  self : RetainedDiagnostics,
) -> Bool {
  self.is_clean() &&
  self.active_shaped_texts == 0 &&
  self.pending_retired_shaped_texts == 0
}

///|
/// Cross-repo layout and shaped-text batch update record addressed by a 64-bit
/// generational `user_tag` (`SceneNodeId::to_u64()`).
///
/// Non-finite `first_baseline` values are normalized to `None` at construction
/// time so `Eq` remains strictly `NaN`-free.
#derive(Eq, Debug)
pub struct LayoutUpdate {
  priv user_tag : UInt64
  priv rect : @math.Rect
  priv content_size : @math.Size?
  priv first_baseline : Double??
  priv shaped_text : @primitive.ShapedTextId?
}

///|
priv enum ValueBindingKind {
  Visual
  LocalTransform
  TransformOrigin
  Rect
  ScrollOffset
  Visible
  ZIndex
  Plane
}

///|
priv struct ValueBindingSlot {
  token : Int32
  effect : @delta_core.EffectHandle
  bind_scope_id : @delta_core.ScopeId?
}

///|
priv struct ListBindingSlot {
  token : Int32
  subscription : @delta_patch.PatchSubscription
  bind_scope_id : @delta_core.ScopeId?
}

///|
priv struct NodeSlot {
  mut parent : @math.SceneNodeId
  children : Array[@math.SceneNodeId]
  mut visual : @primitive.NodeVisual
  mut rect : @math.Rect
  mut content_size : @math.Size
  mut first_baseline : Double?
  mut shaped_text : @primitive.ShapedTextId
  mut local_transform : @math.Transform2D
  mut transform_origin : @math.Vec2
  mut scroll_offset : @math.Vec2
  mut visible : Bool
  mut z_index : Int32
  mut plane_override : Int32?
  mut effective_plane : Int32
  mut committed_plane : Int32
  mut subtree_plane_mask : UInt64
  mut world_self : @math.Transform2D
  mut world_children : @math.Transform2D
  mut effective_visible : Bool
  mut ancestor_clip_world_aabb : @math.Rect?
  mut self_clip_world_aabb : @math.Rect?
  mut children_clip_world_aabb : @math.Rect?
  mut rendered_world_aabb : @math.Rect
  mut subtree_world_aabb : @math.Rect
  mut dirty_flags : Int32
  mut in_dirty_queue : Bool
  mut in_pending_detached : Bool
  mut synced : Bool
  mut pending_expand_aabb : @math.Rect
  mut children_epoch : Int32
  mut node_scope_id : @delta_core.ScopeId?
  mut bind_visual : ValueBindingSlot?
  mut bind_local_transform : ValueBindingSlot?
  mut bind_transform_origin : ValueBindingSlot?
  mut bind_rect : ValueBindingSlot?
  mut bind_scroll_offset : ValueBindingSlot?
  mut bind_visible : ValueBindingSlot?
  mut bind_z_index : ValueBindingSlot?
  mut bind_plane : ValueBindingSlot?
  mut bind_children : ListBindingSlot?
}

///|
fn NodeSlot::new(
  visual : @primitive.NodeVisual,
  rect : @math.Rect,
  local_transform : @math.Transform2D,
  transform_origin : @math.Vec2,
  scroll_offset : @math.Vec2,
  visible : Bool,
  z_index : Int32,
  plane_override : Int32?,
  effective_visible : Bool,
  synced : Bool,
) -> NodeSlot {
  let init_plane = match plane_override {
    Some(p) => p
    None => BASE_PLANE
  }
  {
    parent: @math.SceneNodeId::none(),
    children: [],
    visual,
    rect,
    content_size: @math.Size::zero(),
    first_baseline: None,
    shaped_text: @primitive.ShapedTextId::none(),
    local_transform,
    transform_origin,
    scroll_offset,
    visible,
    z_index,
    plane_override,
    effective_plane: init_plane,
    committed_plane: init_plane,
    subtree_plane_mask: plane_bit(init_plane),
    world_self: @math.Transform2D::identity(),
    world_children: @math.Transform2D::identity(),
    effective_visible,
    ancestor_clip_world_aabb: None,
    self_clip_world_aabb: None,
    children_clip_world_aabb: None,
    rendered_world_aabb: @math.Rect::empty(),
    subtree_world_aabb: @math.Rect::empty(),
    dirty_flags: DIRTY_NONE,
    in_dirty_queue: false,
    in_pending_detached: false,
    synced,
    pending_expand_aabb: @math.Rect::empty(),
    children_epoch: 0,
    node_scope_id: None,
    bind_visual: None,
    bind_local_transform: None,
    bind_transform_origin: None,
    bind_rect: None,
    bind_scroll_offset: None,
    bind_visible: None,
    bind_z_index: None,
    bind_plane: None,
    bind_children: None,
  }
}

///|
/// Acyclic Arena-backed retained 2D scene graph with `@delta.OwnerScope`
/// deterministic lifecycle, dual-matrix kinematics (`W_self` vs `W_children`),
/// frame-latched zero-ghost-pixel damage tracking, and `O(|Δ_scene|)`
/// incremental frame synchronization.
pub struct SceneGraph {
  priv rt : @delta_core.Runtime
  priv mut disposing : Bool
  priv mut dispose_epoch : Int32
  priv arena : @math.GenArena[NodeSlot]
  priv root_id : @math.SceneNodeId
  priv spatial : @spatial.SpatialIndex
  priv damage_config : @spatial.DamageConfig
  priv plane_damages : Map[Int32, @spatial.DamageTracker]
  priv mut full_viewport_all_planes : Bool
  priv mut dirty_nodes : Array[@math.SceneNodeId]
  priv mut dirty_subtree_bounds_ancestors : Array[@math.SceneNodeId]
  priv mut dirty_subtree_planes_ancestors : Array[@math.SceneNodeId]
  priv mut dirty_plane_count : Int32
  priv mut pending_detached : Array[@math.SceneNodeId]
  priv mut last_recomputed_nodes : Int32
  priv mut active_value_bindings : Int32
  priv mut active_list_bindings : Int32
  priv mut next_binding_token : Int32
  priv shaped_text_refs : Map[@primitive.ShapedTextId, Int32]
  // Map preserves insertion order. Removing a reacquired ID unlinks it
  // immediately so repeated changes never accumulate cancelled entries.
  priv mut retired_shaped_texts : Map[@primitive.ShapedTextId, Unit]
}
