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
const DIRTY_KINEMATIC_MASK : Int32 = DIRTY_TRANSFORM |
  DIRTY_CHILDREN_TRANSFORM |
  DIRTY_CLIP |
  DIRTY_VISIBLE |
  DIRTY_VISUAL

///|
/// Retained-mode leak diagnostics for `SceneGraph`.
///
/// Counts live non-root user nodes and active reactive subscriptions so tests
/// can assert `scene.diagnostics().is_clean() && rt.diagnostics().is_clean()`
/// across both manual teardown and `@delta.OwnerScope::dispose()` paths.
#derive(Eq, Debug)
pub struct RetainedDiagnostics {
  active_nodes : Int32
  active_value_bindings : Int32
  active_list_bindings : Int32
}

///|
/// Returns `true` when zero user nodes and zero reactive bindings remain live.
pub fn RetainedDiagnostics::is_clean(self : RetainedDiagnostics) -> Bool {
  self.active_nodes == 0 &&
  self.active_value_bindings == 0 &&
  self.active_list_bindings == 0
}

///|
priv struct NodeSlot {
  mut parent : @math.SceneNodeId
  children : Array[@math.SceneNodeId]
  mut visual : @primitive.NodeVisual
  mut rect : @math.Rect
  content_size : @math.Size
  first_baseline : Double?
  shaped_text : @primitive.ShapedTextId
  mut local_transform : @math.Transform2D
  mut transform_origin : @math.Vec2
  mut scroll_offset : @math.Vec2
  mut visible : Bool
  mut z_index : Int32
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
  mut node_scope_id : @delta_core.ScopeId?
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
  effective_visible : Bool,
  synced : Bool,
) -> NodeSlot {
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
    node_scope_id: None,
  }
}

///|
/// Acyclic Arena-backed retained 2D scene graph with `@delta.OwnerScope`
/// deterministic lifecycle, dual-matrix kinematics (`W_self` vs `W_children`),
/// frame-latched zero-ghost-pixel damage tracking, and `O(|Δ_scene|)`
/// incremental frame synchronization.
pub struct SceneGraph {
  priv rt : @delta_core.Runtime
  priv arena : @math.GenArena[NodeSlot]
  priv root_id : @math.SceneNodeId
  priv spatial : @spatial.SpatialIndex
  priv damage : @spatial.DamageTracker
  priv mut dirty_nodes : Array[@math.SceneNodeId]
  priv mut dirty_subtree_bounds_ancestors : Array[@math.SceneNodeId]
  priv mut pending_detached : Array[@math.SceneNodeId]
  priv mut last_recomputed_nodes : Int32
  priv active_value_bindings : Int32
  priv active_list_bindings : Int32
}
