///|
/// Creates a new `SceneGraph` bound to `@delta_core.Runtime` with an immutable
/// root sentinel node (`root()`).
pub fn SceneGraph::new(
  rt : @delta_core.Runtime,
  damage_config? : @spatial.DamageConfig,
) -> SceneGraph {
  let arena : @math.GenArena[NodeSlot] = @math.GenArena::new()
  let root_slot = NodeSlot::new(
    @primitive.NodeVisual::container(),
    @math.Rect::empty(),
    @math.Transform2D::identity(),
    @math.Vec2::zero(),
    @math.Vec2::zero(),
    true,
    0,
    None,
    true,
    true,
  )
  let root_id = arena.alloc(root_slot)
  let resolved_damage_config = match damage_config {
    Some(cfg) => cfg
    None => @spatial.DamageConfig::default()
  }
  {
    rt,
    disposing: false,
    dispose_epoch: 0,
    arena,
    root_id,
    spatial: @spatial.SpatialIndex::new(),
    damage_config: resolved_damage_config,
    plane_damages: Map([]),
    full_viewport_all_planes: false,
    dirty_nodes: [],
    dirty_subtree_bounds_ancestors: [],
    dirty_subtree_planes_ancestors: [],
    dirty_plane_count: 0,
    pending_detached: [],
    last_recomputed_nodes: 0,
    active_value_bindings: 0,
    active_list_bindings: 0,
    next_binding_token: 1,
    shaped_text_refs: Map([]),
    retired_shaped_texts: Map([]),
  }
}

///|
/// Returns the `@delta_core.Runtime` associated with this scene graph.
pub fn SceneGraph::runtime(self : SceneGraph) -> @delta_core.Runtime {
  self.rt
}

///|
/// Returns the immutable root sentinel node handle.
pub fn SceneGraph::root(self : SceneGraph) -> @math.SceneNodeId {
  self.root_id
}

///|
/// Returns `true` when `id` refers to a currently live node in this graph.
pub fn SceneGraph::contains(self : SceneGraph, id : @math.SceneNodeId) -> Bool {
  self.arena.contains(id)
}

///|
/// Returns a snapshot of retained nodes, reactive bindings and shaped text.
pub fn SceneGraph::diagnostics(self : SceneGraph) -> RetainedDiagnostics {
  let raw_active = self.arena.active_count() - 1
  let active_nodes = if raw_active < 0 { 0 } else { raw_active }
  {
    active_nodes,
    active_value_bindings: self.active_value_bindings,
    active_list_bindings: self.active_list_bindings,
    active_shaped_texts: self.shaped_text_refs.length(),
    pending_retired_shaped_texts: self.retired_shaped_text_count(),
  }
}

///|
/// Removes all user nodes, disposes all owned scopes and reactive bindings
/// (including bindings attached to `root()`), retires any valid `ShapedTextId`
/// handles into the retirement queue, and resets spatial and damage state while
/// keeping the root sentinel intact. Drain retirements even after the last frame.
///
/// During teardown, nested disposal is a no-op and cleanup callbacks cannot
/// create nodes, install bindings or write node properties. The graph is
/// reusable on return. Standalone `remove_node` permits creation during cleanup.
pub fn SceneGraph::dispose(self : SceneGraph) -> Unit {
  if self.disposing {
    return
  }
  self.disposing = true
  // The root keeps its handle. Invalidate pending getters before any cleanup
  // can dispose and reuse the graph within a single binding call.
  self.dispose_epoch += 1
  defer {
    self.disposing = false
  }
  let all_ids = self.arena.ids()
  for i = 0; i < all_ids.length(); i = i + 1 {
    let id = all_ids[i]
    if id != self.root_id {
      ignore(self.remove_node(id))
    }
  }
  let effects_to_dispose : Array[@delta_core.EffectHandle] = []
  let subs_to_dispose : Array[@delta_patch.PatchSubscription] = []
  let scopes_to_dispose : Array[@delta_core.ScopeId] = []
  match self.arena.get(self.root_id) {
    Some(root_slot) => {
      self.release_shaped_text(root_slot)
      self.collect_slot_bindings_for_teardown(
        root_slot, effects_to_dispose, subs_to_dispose, scopes_to_dispose,
      )
      root_slot.children.clear()
      root_slot.children_epoch = root_slot.children_epoch + 1
      root_slot.content_size = @math.Size::zero()
      root_slot.first_baseline = None
      root_slot.rendered_world_aabb = @math.Rect::empty()
      root_slot.subtree_world_aabb = @math.Rect::empty()
      let root_eff = match root_slot.plane_override {
        Some(p) => p
        None => BASE_PLANE
      }
      root_slot.effective_plane = root_eff
      root_slot.committed_plane = root_eff
      root_slot.subtree_plane_mask = plane_bit(root_eff)
      root_slot.dirty_flags = DIRTY_NONE
      root_slot.in_dirty_queue = false
      root_slot.in_pending_detached = false
      root_slot.pending_expand_aabb = @math.Rect::empty()
    }
    None => ()
  }
  for i = 0; i < effects_to_dispose.length(); i = i + 1 {
    effects_to_dispose[i].dispose()
  }
  for i = 0; i < subs_to_dispose.length(); i = i + 1 {
    subs_to_dispose[i].dispose()
  }
  for i = 0; i < scopes_to_dispose.length(); i = i + 1 {
    self.rt.dispose_scope(scopes_to_dispose[i])
  }
  self.dirty_nodes = []
  self.dirty_subtree_bounds_ancestors = []
  self.dirty_subtree_planes_ancestors = []
  self.dirty_plane_count = 0
  self.pending_detached = []
  self.spatial.clear()
  self.plane_damages.clear()
  self.full_viewport_all_planes = false
  self.last_recomputed_nodes = 0
}

///|
/// Nodes and bindings must distinguish a rejected explicit owner from a
/// successful unowned registration. Only the implicit path follows Delta's
/// automatic collection policy, including detachment during a pause.
fn SceneGraph::resolve_child_scope(
  self : SceneGraph,
  scope : @delta_core.OwnerScope?,
) -> (Bool, @delta_core.OwnerScope?) {
  if self.disposing {
    return (false, None)
  }
  match scope {
    Some(s) => {
      let child = self.rt.try_create_child_scope(owner=s)
      (child is Some(_), child)
    }
    None =>
      match self.rt.current_scope() {
        Some(_) => (true, Some(self.rt.create_scope()))
        None => (true, None)
      }
  }
}

///|
/// Allocates a detached scene node. An explicit owner must be active in this
/// runtime, otherwise this returns `SceneNodeId::none()` before allocation.
/// With no explicit owner, automatic cleanup follows the current scope unless
/// child collection is paused. Manual removal disposes the child scope in O(1).
pub fn SceneGraph::create_node(
  self : SceneGraph,
  visual~ : @primitive.NodeVisual = @primitive.NodeVisual::container(),
  rect~ : @math.Rect = @math.Rect::empty(),
  local_transform~ : @math.Transform2D = @math.Transform2D::identity(),
  transform_origin~ : @math.Vec2 = @math.Vec2::zero(),
  scroll_offset~ : @math.Vec2 = @math.Vec2::zero(),
  visible~ : Bool = true,
  z_index~ : Int32 = 0,
  plane~ : Int32? = None,
  scope? : @delta_core.OwnerScope,
) -> @math.SceneNodeId {
  let (scope_ok, node_scope) = self.resolve_child_scope(scope)
  if !scope_ok {
    return @math.SceneNodeId::none()
  }
  let slot = NodeSlot::new(
    visual, rect, local_transform, transform_origin, scroll_offset, visible, z_index,
    plane, false, false,
  )
  let id = self.arena.alloc(slot)
  match node_scope {
    Some(ns) => {
      slot.node_scope_id = Some(ns.id())
      ns.on_cleanup(() => ignore(self.remove_node(id)))
    }
    None => ()
  }
  id
}

///|
/// Recursively removes `id` and its entire subtree from the graph, emitting
/// removal tombstones for any previously rendered bounds, removing entries
/// from `SpatialIndex`, shrinking the former parent's `subtree_world_aabb`,
/// and idempotently disposing all node-owned `@delta` scopes.
///
/// Returns `false` if `id` is `root()` or already removed/invalid.
pub fn SceneGraph::remove_node(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  if id == self.root_id {
    return false
  }
  let parent_id = match self.arena.get(id) {
    None => return false
    Some(slot) => slot.parent
  }
  if parent_id.is_valid() {
    match self.arena.get(parent_id) {
      Some(pslot) => {
        ignore(remove_child_id_from_array(pslot.children, id))
        pslot.children_epoch = pslot.children_epoch + 1
        self.enqueue_subtree_shrink(parent_id)
        self.enqueue_subtree_planes(parent_id)
      }
      None => ()
    }
  }
  let stack : Array[@math.SceneNodeId] = [id]
  let effects_to_dispose : Array[@delta_core.EffectHandle] = []
  let subs_to_dispose : Array[@delta_patch.PatchSubscription] = []
  let scopes_to_dispose : Array[@delta_core.ScopeId] = []
  while !stack.is_empty() {
    match stack.pop() {
      None => break
      Some(cur) =>
        match self.arena.remove(cur) {
          None => ()
          Some(slot) => {
            if !slot.rendered_world_aabb.is_empty() {
              self.record_plane_removal(
                slot.committed_plane,
                slot.rendered_world_aabb,
              )
            }
            if (slot.dirty_flags & DIRTY_PLANE) != 0 {
              self.dirty_plane_count = self.dirty_plane_count - 1
            }
            ignore(self.spatial.remove(cur))
            self.release_shaped_text(slot)
            self.collect_slot_bindings_for_teardown(
              slot, effects_to_dispose, subs_to_dispose, scopes_to_dispose,
            )
            match slot.node_scope_id {
              Some(sid) => {
                slot.node_scope_id = None
                scopes_to_dispose.push(sid)
              }
              None => ()
            }
            let mut ci = slot.children.length() - 1
            while ci >= 0 {
              stack.push(slot.children[ci])
              ci = ci - 1
            }
          }
        }
    }
  }
  for i = 0; i < effects_to_dispose.length(); i = i + 1 {
    effects_to_dispose[i].dispose()
  }
  for i = 0; i < subs_to_dispose.length(); i = i + 1 {
    subs_to_dispose[i].dispose()
  }
  for i = 0; i < scopes_to_dispose.length(); i = i + 1 {
    self.rt.dispose_scope(scopes_to_dispose[i])
  }
  true
}

///|
fn remove_child_id_from_array(
  arr : Array[@math.SceneNodeId],
  target : @math.SceneNodeId,
) -> Bool {
  for i = 0; i < arr.length(); i = i + 1 {
    if arr[i] == target {
      ignore(arr.remove(i))
      return true
    }
  }
  false
}

///|
fn find_child_index(
  arr : Array[@math.SceneNodeId],
  target : @math.SceneNodeId,
) -> Int32 {
  for i = 0; i < arr.length(); i = i + 1 {
    if arr[i] == target {
      return i
    }
  }
  -1
}

///|
fn SceneGraph::is_ancestor_of(
  self : SceneGraph,
  possible_ancestor : @math.SceneNodeId,
  node : @math.SceneNodeId,
) -> Bool {
  let mut cur = node
  while cur.is_valid() {
    if cur == possible_ancestor {
      return true
    }
    match self.arena.get(cur) {
      Some(slot) => cur = slot.parent
      None => break
    }
  }
  false
}

///|
/// Appends `child` to the end of `parent`'s child list.
///
/// Rejects invalid handles, attaching `root()`, self-cycles, and ancestor
/// cycles without mutating the tree.
pub fn SceneGraph::append_child(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  child : @math.SceneNodeId,
) -> Bool {
  match self.arena.get(parent) {
    None => false
    Some(pslot) => self.insert_child(parent, pslot.children.length(), child)
  }
}

///|
/// Inserts `child` into `parent`'s child list at `index` (clamped to valid
/// bounds).
///
/// Rejects invalid handles, attaching `root()`, self-cycles, and ancestor
/// cycles without mutating the tree. Moving an existing sibling within the
/// same parent marks only `DIRTY_ORDER` (zero transform recomputation).
pub fn SceneGraph::insert_child(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  index : Int32,
  child : @math.SceneNodeId,
) -> Bool {
  if child == self.root_id || child == parent {
    return false
  }
  let pslot = match self.arena.get(parent) {
    None => return false
    Some(s) => s
  }
  let cslot = match self.arena.get(child) {
    None => return false
    Some(s) => s
  }
  if self.is_ancestor_of(child, parent) {
    return false
  }
  if cslot.parent == parent {
    let old_idx = find_child_index(pslot.children, child)
    if old_idx < 0 {
      return false
    }
    let max_idx = pslot.children.length() - 1
    let target = if index < 0 {
      0
    } else if index > max_idx {
      max_idx
    } else {
      index
    }
    if target == old_idx {
      return true
    }
    ignore(pslot.children.remove(old_idx))
    pslot.children.insert(target, child)
    pslot.children_epoch = pslot.children_epoch + 1
    self.mark_dirty(child, DIRTY_ORDER)
    return true
  }
  let old_parent = cslot.parent
  if old_parent.is_valid() {
    match self.arena.get(old_parent) {
      Some(old_pslot) => {
        ignore(remove_child_id_from_array(old_pslot.children, child))
        old_pslot.children_epoch = old_pslot.children_epoch + 1
        self.enqueue_subtree_shrink(old_parent)
        self.enqueue_subtree_planes(old_parent)
      }
      None => ()
    }
  }
  let len = pslot.children.length()
  let target = if index < 0 { 0 } else if index > len { len } else { index }
  pslot.children.insert(target, child)
  pslot.children_epoch = pslot.children_epoch + 1
  cslot.parent = parent
  let new_child_eff = self.live_effective_plane_unchecked(child)
  let added_mask = cslot.subtree_plane_mask | plane_bit(new_child_eff)
  cslot.subtree_plane_mask = added_mask
  self.or_plane_mask_up(parent, added_mask)
  if old_parent.is_valid() && !self.is_in_root_tree(parent) {
    if !cslot.in_pending_detached {
      cslot.in_pending_detached = true
      self.pending_detached.push(child)
    }
  }
  self.mark_dirty(
    child,
    DIRTY_TRANSFORM | DIRTY_CLIP | DIRTY_VISIBLE | DIRTY_ORDER | DIRTY_PLANE,
  )
  self.enqueue_subtree_shrink(parent)
  self.enqueue_subtree_planes(parent)
  true
}

///|
/// Detaches `child` from `parent` without destroying `child`'s slot or
/// bindings.
///
/// The former parent's `subtree_world_aabb` is scheduled for exact shrink
/// recomputation, and `child` is queued in `pending_detached` so its old
/// rendered pixels receive removal tombstones on `flush_frame` unless it is
/// re-attached to the root tree before commit.
pub fn SceneGraph::remove_child(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  child : @math.SceneNodeId,
) -> Bool {
  let pslot = match self.arena.get(parent) {
    None => return false
    Some(s) => s
  }
  let cslot = match self.arena.get(child) {
    None => return false
    Some(s) => s
  }
  if cslot.parent != parent {
    return false
  }
  ignore(remove_child_id_from_array(pslot.children, child))
  pslot.children_epoch = pslot.children_epoch + 1
  cslot.parent = @math.SceneNodeId::none()
  self.enqueue_subtree_shrink(parent)
  self.enqueue_subtree_planes(parent)
  if !cslot.in_pending_detached {
    cslot.in_pending_detached = true
    self.pending_detached.push(child)
  }
  true
}

///|
/// Moves `child` under `new_parent` (at optional `index`, or appended to the
/// end when omitted). Rejects invalid handles, `root()`, self-cycles, and
/// ancestor cycles without mutating the tree.
pub fn SceneGraph::reparent(
  self : SceneGraph,
  child : @math.SceneNodeId,
  new_parent : @math.SceneNodeId,
  index? : Int32,
) -> Bool {
  match index {
    Some(idx) => self.insert_child(new_parent, idx, child)
    None => self.append_child(new_parent, child)
  }
}

///|
/// Returns the parent of `id`, or `None` for `root()`, detached nodes, or
/// invalid handles.
pub fn SceneGraph::parent(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.SceneNodeId? {
  match self.arena.get(id) {
    None => None
    Some(slot) => if slot.parent.is_valid() { Some(slot.parent) } else { None }
  }
}

///|
/// Returns a copy of `id`'s direct children in insertion order.
pub fn SceneGraph::children(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Array[@math.SceneNodeId] {
  match self.arena.get(id) {
    None => []
    Some(slot) => slot.children.copy()
  }
}

///|
/// Returns the number of direct children of `id` (`0` if invalid).
pub fn SceneGraph::child_count(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Int32 {
  match self.arena.get(id) {
    None => 0
    Some(slot) => slot.children.length()
  }
}

///|
fn SceneGraph::node_z_index_unchecked(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Int32 {
  match self.arena.get(id) {
    Some(slot) => slot.z_index
    None => 0
  }
}

///|
/// Returns `id`'s direct children sorted in deterministic ascending paint
/// order (`z_index` ascending, preserving stable insertion order for ties).
pub fn SceneGraph::children_in_paint_order(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Array[@math.SceneNodeId] {
  let slot = match self.arena.get(id) {
    None => return []
    Some(s) => s
  }
  let kids = slot.children
  let len = kids.length()
  if len <= 1 {
    return kids.copy()
  }
  let first_z = self.node_z_index_unchecked(kids[0])
  let mut all_same = true
  for i = 1; i < len; i = i + 1 {
    if self.node_z_index_unchecked(kids[i]) != first_z {
      all_same = false
      break
    }
  }
  if all_same {
    return kids.copy()
  }
  let entries : Array[(Int32, Int32, @math.SceneNodeId)] = Array(capacity=len)
  for i = 0; i < len; i = i + 1 {
    let cid = kids[i]
    entries.push((self.node_z_index_unchecked(cid), i, cid))
  }
  entries.sort_by((a, b) => {
    if a.0 < b.0 {
      -1
    } else if a.0 > b.0 {
      1
    } else if a.1 < b.1 {
      -1
    } else if a.1 > b.1 {
      1
    } else {
      0
    }
  })
  let out : Array[@math.SceneNodeId] = Array(capacity=len)
  for i = 0; i < len; i = i + 1 {
    out.push(entries[i].2)
  }
  out
}

///|
/// Returns strict ancestors of `id` in bottom-up bubbling order
/// `[parent(id), parent(parent(id)), ..., top_ancestor]` (excluding `id`).
pub fn SceneGraph::ancestors(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Array[@math.SceneNodeId] {
  let out : Array[@math.SceneNodeId] = []
  let mut cur = match self.arena.get(id) {
    None => return out
    Some(slot) => slot.parent
  }
  while cur.is_valid() {
    out.push(cur)
    match self.arena.get(cur) {
      Some(slot) => cur = slot.parent
      None => break
    }
  }
  out
}

///|
/// Returns the inclusive path from the highest ancestor down to `id`:
/// `[top_ancestor, ..., parent(id), id]` (empty for invalid handles).
pub fn SceneGraph::path_from_root(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Array[@math.SceneNodeId] {
  let out : Array[@math.SceneNodeId] = []
  if !self.arena.contains(id) {
    return out
  }
  let mut cur = id
  while cur.is_valid() {
    out.push(cur)
    match self.arena.get(cur) {
      Some(slot) => cur = slot.parent
      None => break
    }
  }
  out.rev_in_place()
  out
}

///|
/// A cleanup must not requeue the root while disposal clears the dirty queues.
fn SceneGraph::writable_slot(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> NodeSlot? {
  if self.disposing {
    None
  } else {
    self.arena.get(id)
  }
}

///|
/// Updates `id`'s visual description with fine-grained dirty classification
/// (`DIRTY_CLIP`, `DIRTY_COMPOSITE`, `DIRTY_VISUAL`). Short-circuits on
/// equality.
pub fn SceneGraph::set_visual(
  self : SceneGraph,
  id : @math.SceneNodeId,
  visual : @primitive.NodeVisual,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.visual == visual {
    return true
  }
  let old = slot.visual
  let mut flags = DIRTY_NONE
  if old.clip() != visual.clip() {
    flags = flags | DIRTY_CLIP
  }
  if old.opacity() != visual.opacity() ||
    old.blend_mode() != visual.blend_mode() {
    flags = flags | DIRTY_COMPOSITE | DIRTY_VISUAL
  }
  if old.kind() != visual.kind() {
    flags = flags | DIRTY_VISUAL
  }
  slot.visual = visual
  if flags != DIRTY_NONE {
    self.mark_dirty(id, flags)
  }
  true
}

///|
/// Updates `id`'s unscrolled parent-relative layout box. Short-circuits on
/// equality.
pub fn SceneGraph::set_rect(
  self : SceneGraph,
  id : @math.SceneNodeId,
  rect : @math.Rect,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.rect == rect {
    return true
  }
  let size_changed = slot.rect.size() != rect.size()
  slot.rect = rect
  let flags = if size_changed {
    DIRTY_TRANSFORM | DIRTY_VISUAL
  } else {
    DIRTY_TRANSFORM
  }
  self.mark_dirty(id, flags)
  true
}

///|
/// Updates `id`'s local 2D affine transform. Short-circuits on equality.
pub fn SceneGraph::set_local_transform(
  self : SceneGraph,
  id : @math.SceneNodeId,
  transform : @math.Transform2D,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.local_transform == transform {
    return true
  }
  slot.local_transform = transform
  self.mark_dirty(id, DIRTY_TRANSFORM)
  true
}

///|
/// Updates `id`'s transform anchor origin in local coordinates.
/// Short-circuits on equality.
pub fn SceneGraph::set_transform_origin(
  self : SceneGraph,
  id : @math.SceneNodeId,
  origin : @math.Vec2,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.transform_origin == origin {
    return true
  }
  slot.transform_origin = origin
  self.mark_dirty(id, DIRTY_TRANSFORM)
  true
}

///|
/// Updates `id`'s scroll offset, affecting only `W_children` (and descendants)
/// without moving `id`'s own `W_self`, background, border, shadow, or
/// `self_clip_world_aabb`. Short-circuits on equality.
pub fn SceneGraph::set_scroll_offset(
  self : SceneGraph,
  id : @math.SceneNodeId,
  scroll : @math.Vec2,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.scroll_offset == scroll {
    return true
  }
  slot.scroll_offset = scroll
  self.mark_dirty(id, DIRTY_CHILDREN_TRANSFORM)
  true
}

///|
/// Updates `id`'s local visibility flag. Short-circuits on equality.
pub fn SceneGraph::set_visible(
  self : SceneGraph,
  id : @math.SceneNodeId,
  visible : Bool,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.visible == visible {
    return true
  }
  slot.visible = visible
  self.mark_dirty(id, DIRTY_VISIBLE)
  true
}

///|
/// Updates `id`'s stacking order (`z_index`), marking only `DIRTY_ORDER`
/// without triggering subtree matrix recomputation. Short-circuits on equality.
pub fn SceneGraph::set_z_index(
  self : SceneGraph,
  id : @math.SceneNodeId,
  z_index : Int32,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.z_index == z_index {
    return true
  }
  slot.z_index = z_index
  self.mark_dirty(id, DIRTY_ORDER)
  true
}

///|
/// Updates `id`'s render plane override (`Some(p)` assigns `id` and inheriting
/// descendants to plane `p`; `None` inherits from `parent(id)` or falls back
/// to `BASE_PLANE` at `root()`). Short-circuits on equality.
pub fn SceneGraph::set_plane(
  self : SceneGraph,
  id : @math.SceneNodeId,
  plane : Int32?,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.plane_override == plane {
    return true
  }
  slot.plane_override = plane
  let new_eff = self.live_effective_plane_unchecked(id)
  self.or_plane_mask_up(id, plane_bit(new_eff))
  self.mark_dirty(id, DIRTY_PLANE)
  self.enqueue_subtree_planes(id)
  true
}

///|
/// Returns `id`'s current `NodeVisual`, or `None` if `id` is invalid.
pub fn SceneGraph::visual(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @primitive.NodeVisual? {
  self.arena.get(id).map(slot => slot.visual)
}

///|
/// Returns `id`'s unscrolled parent-relative layout box, or `None` if invalid.
pub fn SceneGraph::rect(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Rect? {
  self.arena.get(id).map(slot => slot.rect)
}

///|
/// Returns `id`'s layout box size, or `None` if invalid.
pub fn SceneGraph::size(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Size? {
  self.arena.get(id).map(slot => slot.rect.size())
}

///|
/// Returns `id`'s content overflow size, or `None` if invalid.
pub fn SceneGraph::content_size(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Size? {
  self.arena.get(id).map(slot => slot.content_size)
}

///|
/// Returns `id`'s first-line baseline offset, or `None` if unset or invalid.
pub fn SceneGraph::first_baseline(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Double? {
  match self.arena.get(id) {
    None => None
    Some(slot) => slot.first_baseline
  }
}

///|
/// Returns `id`'s shaped text handle, or `None` if `id` is invalid.
pub fn SceneGraph::shaped_text(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @primitive.ShapedTextId? {
  self.arena.get(id).map(slot => slot.shaped_text)
}

///|
/// Returns `id`'s local affine transform, or `None` if invalid.
pub fn SceneGraph::local_transform(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Transform2D? {
  self.arena.get(id).map(slot => slot.local_transform)
}

///|
/// Returns `id`'s transform anchor origin, or `None` if invalid.
pub fn SceneGraph::transform_origin(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Vec2? {
  self.arena.get(id).map(slot => slot.transform_origin)
}

///|
/// Returns `id`'s scroll offset, or `None` if invalid.
pub fn SceneGraph::scroll_offset(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Vec2? {
  self.arena.get(id).map(slot => slot.scroll_offset)
}

///|
/// Returns `id`'s local visibility flag, or `None` if invalid.
pub fn SceneGraph::visible(self : SceneGraph, id : @math.SceneNodeId) -> Bool? {
  self.arena.get(id).map(slot => slot.visible)
}

///|
/// Returns `id`'s stacking `z_index`, or `None` if invalid.
pub fn SceneGraph::z_index(self : SceneGraph, id : @math.SceneNodeId) -> Int32? {
  self.arena.get(id).map(slot => slot.z_index)
}

///|
/// Returns `id`'s explicit render plane override (`Some(p)` if overridden,
/// `None` if inheriting or if `id` is invalid).
pub fn SceneGraph::plane_override(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Int32? {
  match self.arena.get(id) {
    None => None
    Some(slot) => slot.plane_override
  }
}
