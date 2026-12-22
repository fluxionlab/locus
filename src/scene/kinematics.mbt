///|
fn compute_world_self(
  parent_world_children : @math.Transform2D,
  rect : @math.Rect,
  origin : @math.Vec2,
  local_transform : @math.Transform2D,
) -> @math.Transform2D {
  let layout_t = @math.Transform2D::translate(rect.x(), rect.y())
  let local_around = @math.Transform2D::around_origin(origin, local_transform)
  parent_world_children.mul(layout_t).mul(local_around)
}

///|
fn compute_world_children(
  world_self : @math.Transform2D,
  scroll : @math.Vec2,
) -> @math.Transform2D {
  if scroll.is_zero() {
    world_self
  } else {
    world_self.mul(@math.Transform2D::translate(-scroll.x(), -scroll.y()))
  }
}

///|
fn intersect_opt_rect(a : @math.Rect?, b : @math.Rect?) -> @math.Rect? {
  match (a, b) {
    (None, None) => None
    (Some(r), None) => Some(r)
    (None, Some(r)) => Some(r)
    (Some(ra), Some(rb)) => Some(ra.intersection(rb))
  }
}

///|
fn SceneGraph::plane_tracker(
  self : SceneGraph,
  plane : Int32,
) -> @spatial.DamageTracker {
  match self.plane_damages.get(plane) {
    Some(tracker) => tracker
    None => {
      let tracker = @spatial.DamageTracker::new(config=self.damage_config)
      self.plane_damages.set(plane, tracker)
      tracker
    }
  }
}

///|
fn SceneGraph::record_plane_dirty_rect(
  self : SceneGraph,
  plane : Int32,
  rect : @math.Rect,
) -> Unit {
  if !rect.is_empty() {
    self.plane_tracker(plane).record_dirty_rect(rect)
  }
}

///|
fn SceneGraph::record_plane_removal(
  self : SceneGraph,
  plane : Int32,
  old_aabb : @math.Rect,
) -> Unit {
  if !old_aabb.is_empty() {
    self.plane_tracker(plane).record_removal(old_aabb)
  }
}

///|
fn SceneGraph::or_plane_mask_up(
  self : SceneGraph,
  start : @math.SceneNodeId,
  bits : UInt64,
) -> Unit {
  let mut cur = start
  while cur.is_valid() {
    match self.arena.get(cur) {
      None => break
      Some(slot) => {
        let next_mask = slot.subtree_plane_mask | bits
        if next_mask == slot.subtree_plane_mask {
          break
        }
        slot.subtree_plane_mask = next_mask
        cur = slot.parent
      }
    }
  }
}

///|
fn SceneGraph::live_effective_plane_unchecked(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Int32 {
  let mut cur = id
  while cur.is_valid() {
    match self.arena.get(cur) {
      None => break
      Some(slot) =>
        match slot.plane_override {
          Some(p) => return p
          None => cur = slot.parent
        }
    }
  }
  BASE_PLANE
}

///|
fn SceneGraph::mark_dirty(
  self : SceneGraph,
  id : @math.SceneNodeId,
  flags : Int32,
) -> Unit {
  match self.arena.get(id) {
    None => ()
    Some(slot) => {
      if (flags & DIRTY_PLANE) != 0 && (slot.dirty_flags & DIRTY_PLANE) == 0 {
        self.dirty_plane_count = self.dirty_plane_count + 1
      }
      slot.dirty_flags = slot.dirty_flags | flags
      if !slot.in_dirty_queue {
        slot.in_dirty_queue = true
        self.dirty_nodes.push(id)
      }
    }
  }
}

///|
fn SceneGraph::enqueue_subtree_planes(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Unit {
  match self.arena.get(id) {
    None => ()
    Some(slot) =>
      if (slot.dirty_flags & DIRTY_SUBTREE_PLANES) == 0 {
        slot.dirty_flags = slot.dirty_flags | DIRTY_SUBTREE_PLANES
        self.dirty_subtree_planes_ancestors.push(id)
      }
  }
}

///|
fn SceneGraph::enqueue_subtree_expand(
  self : SceneGraph,
  id : @math.SceneNodeId,
  expanded_aabb : @math.Rect,
) -> Unit {
  match self.arena.get(id) {
    None => ()
    Some(slot) => {
      slot.pending_expand_aabb = slot.pending_expand_aabb.union(expanded_aabb)
      if (slot.dirty_flags & DIRTY_SUBTREE_BOUNDS) == 0 {
        slot.dirty_flags = slot.dirty_flags | DIRTY_SUBTREE_BOUNDS
        self.dirty_subtree_bounds_ancestors.push(id)
      }
    }
  }
}

///|
fn SceneGraph::enqueue_subtree_shrink(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Unit {
  match self.arena.get(id) {
    None => ()
    Some(slot) => {
      slot.dirty_flags = slot.dirty_flags | DIRTY_SUBTREE_SHRINK
      if (slot.dirty_flags & DIRTY_SUBTREE_BOUNDS) == 0 {
        slot.dirty_flags = slot.dirty_flags | DIRTY_SUBTREE_BOUNDS
        self.dirty_subtree_bounds_ancestors.push(id)
      }
    }
  }
}

///|
/// Returns the depth of `id` relative to `root()` (`0` for `root()`), or `-1`
/// if `id` is dead or not currently connected to `root()`.
fn SceneGraph::depth_if_in_root_tree(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Int32 {
  if !self.arena.contains(id) {
    return -1
  }
  let mut cur = id
  let mut depth : Int32 = 0
  while cur != self.root_id {
    match self.arena.get(cur) {
      None => return -1
      Some(slot) => {
        if !slot.parent.is_valid() {
          return -1
        }
        cur = slot.parent
        depth = depth + 1
      }
    }
  }
  depth
}

///|
fn SceneGraph::is_in_root_tree(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.depth_if_in_root_tree(id) >= 0
}

///|
/// Evaluates live `(W_self, W_children)` along `id`'s ancestor chain without
/// mutating any cached transforms, latched AABBs, or dirty flags.
fn SceneGraph::evaluate_live_transforms(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> (@math.Transform2D, @math.Transform2D)? {
  if !self.arena.contains(id) {
    return None
  }
  let chain = self.path_from_root(id)
  let mut w_self = @math.Transform2D::identity()
  let mut w_children = @math.Transform2D::identity()
  for i = 0; i < chain.length(); i = i + 1 {
    match self.arena.get(chain[i]) {
      None => return None
      Some(slot) => {
        w_self = compute_world_self(
          w_children,
          slot.rect,
          slot.transform_origin,
          slot.local_transform,
        )
        w_children = compute_world_children(w_self, slot.scroll_offset)
      }
    }
  }
  Some((w_self, w_children))
}

///|
/// Evaluates live `(ancestor_clip, self_clip, children_clip)` along `id`'s
/// ancestor chain without mutating any cached state or dirty flags.
fn SceneGraph::evaluate_live_clips(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> (@math.Rect?, @math.Rect?, @math.Rect?)? {
  if !self.arena.contains(id) {
    return None
  }
  let chain = self.path_from_root(id)
  let mut w_children = @math.Transform2D::identity()
  let mut ancestor_clip : @math.Rect? = None
  let mut self_clip : @math.Rect? = None
  let mut children_clip : @math.Rect? = None
  for i = 0; i < chain.length(); i = i + 1 {
    match self.arena.get(chain[i]) {
      None => return None
      Some(slot) => {
        let w_self = compute_world_self(
          w_children,
          slot.rect,
          slot.transform_origin,
          slot.local_transform,
        )
        w_children = compute_world_children(w_self, slot.scroll_offset)
        ancestor_clip = children_clip
        self_clip = match slot.visual.clip().local_aabb() {
          None => None
          Some(local_r) => Some(w_self.transform_rect_aabb(local_r))
        }
        children_clip = intersect_opt_rect(ancestor_clip, self_clip)
      }
    }
  }
  Some((ancestor_clip, self_clip, children_clip))
}

///|
/// Returns `id`'s current world transform governing its own visuals, clip box,
/// and hit-testing (`W_self`).
///
/// Reads the cached matrix in `O(1)` when the graph is clean; when uncommitted
/// dirty mutations exist, evaluates live along the `O(depth)` ancestor chain
/// without disturbing frame-latched AABBs.
pub fn SceneGraph::world_self_transform(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Transform2D? {
  match self.arena.get(id) {
    None => None
    Some(slot) =>
      if self.dirty_nodes.is_empty() &&
        self.pending_detached.is_empty() &&
        slot.synced {
        Some(slot.world_self)
      } else {
        self.evaluate_live_transforms(id).map(pair => pair.0)
      }
  }
}

///|
/// Returns `id`'s current world transform passed to its children
/// (`W_children = W_self * Translate(-scroll.x, -scroll.y)`).
pub fn SceneGraph::world_children_transform(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Transform2D? {
  match self.arena.get(id) {
    None => None
    Some(slot) =>
      if self.dirty_nodes.is_empty() &&
        self.pending_detached.is_empty() &&
        slot.synced {
        Some(slot.world_children)
      } else {
        self.evaluate_live_transforms(id).map(pair => pair.1)
      }
  }
}

///|
/// Returns `id`'s effective render plane (resolving inheritance from ancestors
/// and falling back to `BASE_PLANE`), or `None` if `id` is invalid.
///
/// Reads the cached value in `O(1)` when clean; when uncommitted plane or
/// detach mutations exist, evaluates live along the `O(depth)` ancestor chain.
pub fn SceneGraph::effective_plane(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Int32? {
  match self.arena.get(id) {
    None => None
    Some(slot) =>
      if self.dirty_plane_count == 0 &&
        self.pending_detached.is_empty() &&
        slot.synced {
        Some(slot.effective_plane)
      } else {
        Some(self.live_effective_plane_unchecked(id))
      }
  }
}

///|
/// Returns `true` if `id` or any descendant in its subtree may belong to
/// `plane`. Guaranteed zero false negatives in both clean and dirty states;
/// skips unrelated subtrees in `O(1)` via the 64-bit `subtree_plane_mask`.
pub fn SceneGraph::subtree_may_contain_plane(
  self : SceneGraph,
  id : @math.SceneNodeId,
  plane : Int32,
) -> Bool {
  match self.arena.get(id) {
    None => false
    Some(slot) => {
      let bit = plane_bit(plane)
      if (slot.subtree_plane_mask & bit) != 0UL {
        true
      } else if self.dirty_plane_count == 0 &&
        self.pending_detached.is_empty() &&
        slot.synced {
        false
      } else {
        self.live_effective_plane_unchecked(id) == plane
      }
    }
  }
}

///|
/// Returns `true` if `id` has an uncommitted `DIRTY_PLANE` mutation waiting
/// for frame commit.
pub fn SceneGraph::has_dirty_plane(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  match self.arena.get(id) {
    None => false
    Some(slot) => (slot.dirty_flags & DIRTY_PLANE) != 0
  }
}

///|
/// Returns `true` when `id` is live, attached to `root()`, and every node on
/// the path from `root()` to `id` has `visible == true`.
pub fn SceneGraph::is_effectively_visible(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  match self.arena.get(id) {
    None => false
    Some(slot) =>
      if self.dirty_nodes.is_empty() &&
        self.pending_detached.is_empty() &&
        slot.synced {
        slot.effective_visible
      } else {
        let mut cur = id
        while true {
          match self.arena.get(cur) {
            None => return false
            Some(cslot) => {
              if !cslot.visible {
                return false
              }
              if cur == self.root_id {
                return true
              }
              if !cslot.parent.is_valid() {
                return false
              }
              cur = cslot.parent
            }
          }
        }
        false
      }
  }
}

///|
/// Transforms a local-space point of `id` into world coordinates using `W_self`.
pub fn SceneGraph::local_to_world_point(
  self : SceneGraph,
  id : @math.SceneNodeId,
  point : @math.Vec2,
) -> @math.Vec2? {
  self.world_self_transform(id).map(w => w.transform_point(point))
}

///|
/// Transforms a world-space point into `id`'s local coordinates using
/// `W_self.inverse()`. Returns `None` if `id` is invalid or `W_self` is
/// singular/non-invertible (never produces `NaN` or `Infinity`).
pub fn SceneGraph::world_to_local_point(
  self : SceneGraph,
  id : @math.SceneNodeId,
  point : @math.Vec2,
) -> @math.Vec2? {
  match self.world_self_transform(id) {
    None => None
    Some(w_self) =>
      match w_self.inverse() {
        None => None
        Some(inv) => Some(inv.transform_point(point))
      }
  }
}

///|
/// Transforms a local-space rectangle of `id` into its world-space axis-aligned
/// bounding box using `W_self` (supporting Desktop IME caret/candidate window
/// and accessibility bounds queries).
pub fn SceneGraph::local_to_world_rect(
  self : SceneGraph,
  id : @math.SceneNodeId,
  local_rect : @math.Rect,
) -> @math.Rect? {
  self.world_self_transform(id).map(w => w.transform_rect_aabb(local_rect))
}

///|
/// Returns the frame-latched world-space rendered ink AABB of `id` from the
/// last committed `flush_frame`, or `None` if `id` is invalid.
///
/// Never overwritten prematurely by mid-frame mutations.
pub fn SceneGraph::rendered_world_aabb(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Rect? {
  self.arena.get(id).map(slot => slot.rendered_world_aabb)
}

///|
/// Returns the frame-latched world-space union AABB of `id` and all its
/// descendants from the last committed `flush_frame`, or `None` if `id` is
/// invalid.
pub fn SceneGraph::subtree_world_aabb(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Rect? {
  self.arena.get(id).map(slot => slot.subtree_world_aabb)
}

///|
/// Returns the effective world-space clip AABB inherited strictly from `id`'s
/// ancestors (excluding `id`'s own `self.clip`). `None` means unclipped by
/// ancestors; `Some(Rect::empty())` means completely clipped out.
pub fn SceneGraph::ancestor_clip_world_aabb(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Rect? {
  match self.arena.get(id) {
    None => None
    Some(slot) =>
      if self.dirty_nodes.is_empty() &&
        self.pending_detached.is_empty() &&
        slot.synced {
        slot.ancestor_clip_world_aabb
      } else {
        match self.evaluate_live_clips(id) {
          Some((anc, _, _)) => anc
          None => None
        }
      }
  }
}

///|
/// Returns `id`'s own `visual.clip().local_aabb()` transformed by `W_self(id)`,
/// or `None` when `id` has `ClipShape::None` or is invalid.
pub fn SceneGraph::self_clip_world_aabb(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Rect? {
  match self.arena.get(id) {
    None => None
    Some(slot) =>
      if self.dirty_nodes.is_empty() &&
        self.pending_detached.is_empty() &&
        slot.synced {
        slot.self_clip_world_aabb
      } else {
        match self.evaluate_live_clips(id) {
          Some((_, self_c, _)) => self_c
          None => None
        }
      }
  }
}

///|
/// Returns the effective world-space clip AABB propagated to `id`'s children:
/// `intersect_opt(ancestor_clip_world_aabb(id), self_clip_world_aabb(id))`.
pub fn SceneGraph::children_clip_world_aabb(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> @math.Rect? {
  match self.arena.get(id) {
    None => None
    Some(slot) =>
      if self.dirty_nodes.is_empty() &&
        self.pending_detached.is_empty() &&
        slot.synced {
        slot.children_clip_world_aabb
      } else {
        match self.evaluate_live_clips(id) {
          Some((_, _, child_c)) => child_c
          None => None
        }
      }
  }
}

///|
fn SceneGraph::clear_detached_subtree(
  self : SceneGraph,
  root_id : @math.SceneNodeId,
) -> Unit {
  let stack : Array[@math.SceneNodeId] = [root_id]
  while !stack.is_empty() {
    match stack.pop() {
      None => break
      Some(cur) =>
        match self.arena.get(cur) {
          None => ()
          Some(slot) => {
            if !slot.rendered_world_aabb.is_empty() {
              self.record_plane_removal(
                slot.committed_plane,
                slot.rendered_world_aabb,
              )
              slot.rendered_world_aabb = @math.Rect::empty()
            }
            slot.committed_plane = slot.effective_plane
            ignore(self.spatial.remove(cur))
            slot.subtree_world_aabb = @math.Rect::empty()
            slot.effective_visible = false
            if (slot.dirty_flags & DIRTY_PLANE) != 0 {
              self.dirty_plane_count = self.dirty_plane_count - 1
            }
            slot.dirty_flags = DIRTY_NONE
            slot.in_dirty_queue = false
            slot.in_pending_detached = false
            slot.synced = false
            slot.pending_expand_aabb = @math.Rect::empty()
            for i = 0; i < slot.children.length(); i = i + 1 {
              stack.push(slot.children[i])
            }
          }
        }
    }
  }
}

///|
fn SceneGraph::record_subtree_damage_by_plane(
  self : SceneGraph,
  root_id : @math.SceneNodeId,
  use_committed_plane : Bool,
) -> Unit {
  let slot = match self.arena.get(root_id) {
    None => return
    Some(s) => s
  }
  if slot.subtree_world_aabb.is_empty() {
    return
  }
  match single_non_overflow_plane(slot.subtree_plane_mask) {
    Some(p) => self.record_plane_dirty_rect(p, slot.subtree_world_aabb)
    None => {
      let stack : Array[@math.SceneNodeId] = [root_id]
      while !stack.is_empty() {
        match stack.pop() {
          None => break
          Some(cur) =>
            match self.arena.get(cur) {
              None => ()
              Some(nslot) => {
                if !nslot.rendered_world_aabb.is_empty() {
                  let plane = if use_committed_plane {
                    nslot.committed_plane
                  } else {
                    nslot.effective_plane
                  }
                  self.record_plane_dirty_rect(plane, nslot.rendered_world_aabb)
                }
                for i = 0; i < nslot.children.length(); i = i + 1 {
                  stack.push(nslot.children[i])
                }
              }
            }
        }
      }
    }
  }
}

///|
fn SceneGraph::flush_subtree(
  self : SceneGraph,
  id : @math.SceneNodeId,
  parent_w_children : @math.Transform2D,
  parent_effective_visible : Bool,
  parent_children_clip : @math.Rect?,
  parent_effective_plane : Int32,
  force_transform : Bool,
  force_clip : Bool,
  force_visible : Bool,
  force_plane : Bool,
) -> Unit {
  let slot = match self.arena.get(id) {
    None => return
    Some(s) => s
  }
  let flags = slot.dirty_flags
  if (flags & DIRTY_PLANE) != 0 {
    self.dirty_plane_count = self.dirty_plane_count - 1
  }
  slot.dirty_flags = flags &
    (DIRTY_SUBTREE_BOUNDS | DIRTY_SUBTREE_SHRINK | DIRTY_SUBTREE_PLANES)
  let was_synced = slot.synced
  let need_self_transform = !was_synced ||
    force_transform ||
    (flags & DIRTY_TRANSFORM) != 0
  let need_children_transform = need_self_transform ||
    (flags & DIRTY_CHILDREN_TRANSFORM) != 0
  let need_clip = !was_synced ||
    force_clip ||
    need_self_transform ||
    (flags & DIRTY_CLIP) != 0
  let need_visible = !was_synced ||
    force_visible ||
    (flags & DIRTY_VISIBLE) != 0
  let need_visual = (flags & DIRTY_VISUAL) != 0
  let need_plane = !was_synced || force_plane || (flags & DIRTY_PLANE) != 0

  if need_self_transform || need_children_transform || need_clip || need_visible {
    self.last_recomputed_nodes = self.last_recomputed_nodes + 1
  }

  let old_w_self = slot.world_self
  if need_self_transform {
    slot.world_self = compute_world_self(
      parent_w_children,
      slot.rect,
      slot.transform_origin,
      slot.local_transform,
    )
  }
  let self_transform_changed = need_self_transform &&
    (!was_synced || slot.world_self != old_w_self)

  let mut child_force_transform = false
  if need_children_transform {
    let old_w_children = slot.world_children
    let new_w_children = compute_world_children(
      slot.world_self,
      slot.scroll_offset,
    )
    slot.world_children = new_w_children
    if !was_synced || force_transform || new_w_children != old_w_children {
      child_force_transform = true
    }
  }

  let mut child_force_visible = false
  if need_visible {
    let old_vis = slot.effective_visible
    let new_vis = parent_effective_visible && slot.visible
    slot.effective_visible = new_vis
    if !was_synced || force_visible || new_vis != old_vis {
      child_force_visible = true
    }
  }

  let mut child_force_clip = false
  if need_clip {
    let old_children_clip = slot.children_clip_world_aabb
    slot.ancestor_clip_world_aabb = parent_children_clip
    let new_self_clip = match slot.visual.clip().local_aabb() {
      None => None
      Some(local_r) => Some(slot.world_self.transform_rect_aabb(local_r))
    }
    slot.self_clip_world_aabb = new_self_clip
    let new_children_clip = intersect_opt_rect(
      parent_children_clip, new_self_clip,
    )
    slot.children_clip_world_aabb = new_children_clip
    if !was_synced || force_clip || new_children_clip != old_children_clip {
      child_force_clip = true
    }
  }

  let mut child_force_plane = false
  if need_plane {
    let old_eff_plane = slot.effective_plane
    let new_eff_plane = match slot.plane_override {
      Some(p) => p
      None => parent_effective_plane
    }
    slot.effective_plane = new_eff_plane
    if !was_synced || new_eff_plane != old_eff_plane {
      child_force_plane = true
    }
    if !was_synced ||
      new_eff_plane != old_eff_plane ||
      (flags & DIRTY_PLANE) != 0 {
      self.enqueue_subtree_planes(id)
    }
  }

  slot.synced = true

  let old_committed_plane = slot.committed_plane
  let new_eff_plane = slot.effective_plane
  let plane_changed = old_committed_plane != new_eff_plane

  if need_self_transform ||
    need_clip ||
    need_visible ||
    need_visual ||
    plane_changed {
    let old_rendered = slot.rendered_world_aabb
    let new_rendered = if need_self_transform ||
      need_clip ||
      need_visible ||
      need_visual {
      if !slot.effective_visible {
        @math.Rect::empty()
      } else {
        let local_ink = slot.visual.local_ink_bounds(slot.rect.size())
        if local_ink.is_empty() {
          @math.Rect::empty()
        } else {
          let world_ink = slot.world_self.transform_rect_aabb(local_ink)
          match slot.ancestor_clip_world_aabb {
            None => world_ink
            Some(clip_r) => world_ink.intersection(clip_r)
          }
        }
      }
    } else {
      old_rendered
    }
    if plane_changed {
      self.record_plane_removal(old_committed_plane, old_rendered)
      self.record_plane_dirty_rect(new_eff_plane, new_rendered)
      slot.committed_plane = new_eff_plane
      if new_rendered != old_rendered {
        slot.rendered_world_aabb = new_rendered
        if new_rendered.is_empty() {
          ignore(self.spatial.remove(id))
        } else {
          ignore(self.spatial.upsert(id, new_rendered))
        }
        if old_rendered.is_empty() || new_rendered.contains_rect(old_rendered) {
          self.enqueue_subtree_expand(id, new_rendered)
        } else {
          self.enqueue_subtree_shrink(id)
        }
      }
    } else if new_rendered != old_rendered {
      self.record_plane_removal(old_committed_plane, old_rendered)
      self.record_plane_dirty_rect(new_eff_plane, new_rendered)
      slot.rendered_world_aabb = new_rendered
      if new_rendered.is_empty() {
        ignore(self.spatial.remove(id))
      } else {
        ignore(self.spatial.upsert(id, new_rendered))
      }
      if old_rendered.is_empty() || new_rendered.contains_rect(old_rendered) {
        self.enqueue_subtree_expand(id, new_rendered)
      } else {
        self.enqueue_subtree_shrink(id)
      }
    } else if !new_rendered.is_empty() &&
      (need_visual || self_transform_changed) {
      self.record_plane_dirty_rect(new_eff_plane, new_rendered)
    }
  }

  if child_force_transform ||
    child_force_clip ||
    child_force_visible ||
    child_force_plane {
    let w_children = slot.world_children
    let eff_vis = slot.effective_visible
    let c_clip = slot.children_clip_world_aabb
    let eff_plane = slot.effective_plane
    for i = 0; i < slot.children.length(); i = i + 1 {
      self.flush_subtree(
        slot.children[i],
        w_children,
        eff_vis,
        c_clip,
        eff_plane,
        child_force_transform,
        child_force_clip,
        child_force_visible,
        child_force_plane,
      )
    }
  }
}

///|
fn push_into_depth_bucket(
  buckets : Array[Array[@math.SceneNodeId]],
  depth : Int32,
  id : @math.SceneNodeId,
) -> Unit {
  while buckets.length() <= depth {
    buckets.push([])
  }
  buckets[depth].push(id)
}

///|
/// Incrementally commits all pending scene mutations in `O(|Δ_scene|)` time
/// and returns bounded coalesced damage rectangles partitioned by render plane
/// (ascending plane IDs, omitting planes with empty damage; static frames
/// strictly return an empty `Map`).
pub fn SceneGraph::flush_frame_by_plane(
  self : SceneGraph,
  viewport? : @math.Rect,
) -> Map[Int32, Array[@math.Rect]] {
  self.last_recomputed_nodes = 0

  // Step 1: Process detached subtrees.
  let detached = self.pending_detached
  self.pending_detached = []
  for i = 0; i < detached.length(); i = i + 1 {
    let id = detached[i]
    match self.arena.get(id) {
      None => ()
      Some(slot) => {
        slot.in_pending_detached = false
        if !self.is_in_root_tree(id) {
          self.clear_detached_subtree(id)
        }
      }
    }
  }

  // Step 2: Bucket dirty nodes by ascending depth and harvest subtree-damage nodes.
  let raw_dirty = self.dirty_nodes
  self.dirty_nodes = []
  let dirty_buckets : Array[Array[@math.SceneNodeId]] = []
  let subtree_damage_nodes : Array[@math.SceneNodeId] = []
  for i = 0; i < raw_dirty.length(); i = i + 1 {
    let id = raw_dirty[i]
    match self.arena.get(id) {
      None => ()
      Some(slot) => {
        slot.in_dirty_queue = false
        let d = self.depth_if_in_root_tree(id)
        if d < 0 {
          if slot.synced ||
            !slot.rendered_world_aabb.is_empty() ||
            !slot.subtree_world_aabb.is_empty() {
            self.clear_detached_subtree(id)
          } else {
            if (slot.dirty_flags & DIRTY_PLANE) != 0 {
              self.dirty_plane_count = self.dirty_plane_count - 1
            }
            slot.dirty_flags = DIRTY_NONE
            slot.pending_expand_aabb = @math.Rect::empty()
          }
        } else {
          let flags = slot.dirty_flags
          if (flags & (DIRTY_COMPOSITE | DIRTY_ORDER)) != 0 ||
            ((flags & DIRTY_CLIP) != 0 && !slot.children.is_empty()) {
            subtree_damage_nodes.push(id)
          }
          slot.dirty_flags = flags &
            (
              DIRTY_KINEMATIC_MASK |
              DIRTY_SUBTREE_BOUNDS |
              DIRTY_SUBTREE_SHRINK |
              DIRTY_SUBTREE_PLANES
            )
          if (slot.dirty_flags & DIRTY_KINEMATIC_MASK) != 0 {
            push_into_depth_bucket(dirty_buckets, d, id)
          }
        }
      }
    }
  }

  // Record pre-update subtree damage BEFORE Step 2 mutates rendered bounds and
  // committed planes on descendants.
  for i = 0; i < subtree_damage_nodes.length(); i = i + 1 {
    self.record_subtree_damage_by_plane(subtree_damage_nodes[i], true)
  }

  for d = 0; d < dirty_buckets.length(); d = d + 1 {
    let bucket = dirty_buckets[d]
    for i = 0; i < bucket.length(); i = i + 1 {
      let id = bucket[i]
      match self.arena.get(id) {
        None => ()
        Some(slot) =>
          if (slot.dirty_flags & DIRTY_KINEMATIC_MASK) != 0 {
            if id == self.root_id {
              self.flush_subtree(
                id,
                @math.Transform2D::identity(),
                true,
                None,
                BASE_PLANE,
                false,
                false,
                false,
                false,
              )
            } else {
              match self.arena.get(slot.parent) {
                None => ()
                Some(pslot) =>
                  self.flush_subtree(
                    id,
                    pslot.world_children,
                    pslot.effective_visible,
                    pslot.children_clip_world_aabb,
                    pslot.effective_plane,
                    false,
                    false,
                    false,
                    false,
                  )
              }
            }
          }
      }
    }
  }

  // Step 3a: Bottom-up subtree_world_aabb refresh (deepest first).
  let raw_sub = self.dirty_subtree_bounds_ancestors
  self.dirty_subtree_bounds_ancestors = []
  let sub_buckets : Array[Array[@math.SceneNodeId]] = []
  for i = 0; i < raw_sub.length(); i = i + 1 {
    let id = raw_sub[i]
    match self.arena.get(id) {
      None => ()
      Some(slot) => {
        let d = self.depth_if_in_root_tree(id)
        if d < 0 {
          slot.dirty_flags = slot.dirty_flags &
            (DIRTY_SUBTREE_BOUNDS | DIRTY_SUBTREE_SHRINK).lnot()
          slot.pending_expand_aabb = @math.Rect::empty()
        } else {
          push_into_depth_bucket(sub_buckets, d, id)
        }
      }
    }
  }

  let mut d = sub_buckets.length() - 1
  while d >= 0 {
    let bucket = sub_buckets[d]
    for i = 0; i < bucket.length(); i = i + 1 {
      let id = bucket[i]
      match self.arena.get(id) {
        None => ()
        Some(slot) => {
          let needs_exact = (slot.dirty_flags & DIRTY_SUBTREE_SHRINK) != 0
          slot.dirty_flags = slot.dirty_flags &
            (DIRTY_SUBTREE_BOUNDS | DIRTY_SUBTREE_SHRINK).lnot()
          let pending_exp = slot.pending_expand_aabb
          slot.pending_expand_aabb = @math.Rect::empty()
          let old_sub = slot.subtree_world_aabb
          let new_sub = if needs_exact {
            let mut acc = slot.rendered_world_aabb
            for j = 0; j < slot.children.length(); j = j + 1 {
              match self.arena.get(slot.children[j]) {
                Some(cslot) => acc = acc.union(cslot.subtree_world_aabb)
                None => ()
              }
            }
            acc
          } else {
            old_sub.union(slot.rendered_world_aabb).union(pending_exp)
          }
          if new_sub != old_sub {
            slot.subtree_world_aabb = new_sub
            if d > 0 && slot.parent.is_valid() {
              match self.arena.get(slot.parent) {
                None => ()
                Some(pslot) => {
                  let p_sub = pslot.subtree_world_aabb
                  let monotonic = old_sub.is_empty() ||
                    new_sub.contains_rect(old_sub)
                  let strictly_interior = !p_sub.is_empty() &&
                    !old_sub.is_empty() &&
                    old_sub.min_x() > p_sub.min_x() &&
                    old_sub.max_x() < p_sub.max_x() &&
                    old_sub.min_y() > p_sub.min_y() &&
                    old_sub.max_y() < p_sub.max_y()
                  if monotonic || strictly_interior {
                    pslot.pending_expand_aabb = pslot.pending_expand_aabb.union(
                      new_sub,
                    )
                  } else {
                    pslot.dirty_flags = pslot.dirty_flags | DIRTY_SUBTREE_SHRINK
                  }
                  if (pslot.dirty_flags & DIRTY_SUBTREE_BOUNDS) == 0 {
                    pslot.dirty_flags = pslot.dirty_flags | DIRTY_SUBTREE_BOUNDS
                    sub_buckets[d - 1].push(slot.parent)
                  }
                }
              }
            }
          }
        }
      }
    }
    d = d - 1
  }

  // Step 3b: Bottom-up subtree_plane_mask refresh (independent of AABB changes).
  let raw_sub_planes = self.dirty_subtree_planes_ancestors
  self.dirty_subtree_planes_ancestors = []
  let sub_plane_buckets : Array[Array[@math.SceneNodeId]] = []
  for i = 0; i < raw_sub_planes.length(); i = i + 1 {
    let id = raw_sub_planes[i]
    match self.arena.get(id) {
      None => ()
      Some(slot) => {
        let pd = self.depth_if_in_root_tree(id)
        if pd < 0 {
          slot.dirty_flags = slot.dirty_flags & DIRTY_SUBTREE_PLANES.lnot()
        } else {
          push_into_depth_bucket(sub_plane_buckets, pd, id)
        }
      }
    }
  }

  let mut dp = sub_plane_buckets.length() - 1
  while dp >= 0 {
    let bucket = sub_plane_buckets[dp]
    for i = 0; i < bucket.length(); i = i + 1 {
      let id = bucket[i]
      match self.arena.get(id) {
        None => ()
        Some(slot) => {
          slot.dirty_flags = slot.dirty_flags & DIRTY_SUBTREE_PLANES.lnot()
          let old_mask = slot.subtree_plane_mask
          let mut new_mask = plane_bit(slot.effective_plane)
          for j = 0; j < slot.children.length(); j = j + 1 {
            match self.arena.get(slot.children[j]) {
              Some(cslot) => new_mask = new_mask | cslot.subtree_plane_mask
              None => ()
            }
          }
          if new_mask != old_mask {
            slot.subtree_plane_mask = new_mask
            if dp > 0 && slot.parent.is_valid() {
              match self.arena.get(slot.parent) {
                None => ()
                Some(pslot) =>
                  if (pslot.dirty_flags & DIRTY_SUBTREE_PLANES) == 0 {
                    pslot.dirty_flags = pslot.dirty_flags | DIRTY_SUBTREE_PLANES
                    sub_plane_buckets[dp - 1].push(slot.parent)
                  }
              }
            }
          }
        }
      }
    }
    dp = dp - 1
  }

  // Step 3c: Record post-update subtree damage for composite/order/clip nodes.
  for i = 0; i < subtree_damage_nodes.length(); i = i + 1 {
    self.record_subtree_damage_by_plane(subtree_damage_nodes[i], false)
  }

  // Step 4: Expand full_viewport_all_planes across all active planes and flush.
  if self.full_viewport_all_planes {
    self.full_viewport_all_planes = false
    self.plane_tracker(BASE_PLANE).mark_full_viewport()
    self.plane_damages.each(fn(_plane, tracker) { tracker.mark_full_viewport() })
    match self.arena.get(self.root_id) {
      None => ()
      Some(root_slot) => {
        let root_mask = root_slot.subtree_plane_mask
        for bit_idx = 0; bit_idx < 63; bit_idx = bit_idx + 1 {
          if (root_mask & (1UL << bit_idx)) != 0UL {
            self.plane_tracker(bit_idx).mark_full_viewport()
          }
        }
        if (root_mask & PLANE_MASK_OVERFLOW) != 0UL {
          let stack : Array[@math.SceneNodeId] = [self.root_id]
          while !stack.is_empty() {
            match stack.pop() {
              None => break
              Some(cur) =>
                match self.arena.get(cur) {
                  None => ()
                  Some(slot) =>
                    if (slot.subtree_plane_mask & PLANE_MASK_OVERFLOW) != 0UL {
                      let p = slot.effective_plane
                      if p < 0 || p >= 63 {
                        self.plane_tracker(p).mark_full_viewport()
                      }
                      for i = 0; i < slot.children.length(); i = i + 1 {
                        stack.push(slot.children[i])
                      }
                    }
                }
            }
          }
        }
      }
    }
  }

  let result : Map[Int32, Array[@math.Rect]] = Map([])
  if !self.plane_damages.is_empty() {
    let planes = self.plane_damages.keys().to_array()
    planes.sort()
    for i = 0; i < planes.length(); i = i + 1 {
      let plane = planes[i]
      match self.plane_damages.get(plane) {
        None => ()
        Some(tracker) => {
          let rects = match viewport {
            Some(vp) => tracker.flush(viewport=vp)
            None => tracker.flush()
          }
          if !rects.is_empty() {
            result.set(plane, rects)
          }
        }
      }
    }
    self.plane_damages.clear()
  }
  result
}

///|
/// Incrementally commits all pending scene mutations in `O(|Δ_scene|)` time
/// and returns bounded coalesced damage rectangles merged across all planes
/// (clipped to `viewport` when provided). Static frames strictly return `[]`.
pub fn SceneGraph::flush_frame(
  self : SceneGraph,
  viewport? : @math.Rect,
) -> Array[@math.Rect] {
  let by_plane = self.flush_frame_by_plane(viewport?)
  if by_plane.is_empty() {
    return []
  }
  if by_plane.length() == 1 {
    let mut single : Array[@math.Rect] = []
    by_plane.each(fn(_plane, rects) { single = rects })
    return single
  }
  let merged = @spatial.DamageTracker::new(config=self.damage_config)
  by_plane.each(fn(_plane, rects) {
    for i = 0; i < rects.length(); i = i + 1 {
      merged.record_dirty_rect(rects[i])
    }
  })
  match viewport {
    Some(vp) => merged.flush(viewport=vp)
    None => merged.flush()
  }
}

///|
/// Marks the full viewport dirty for all active planes (at minimum `BASE_PLANE`
/// plus all planes with live nodes or pending damage) on the next flush.
pub fn SceneGraph::mark_full_viewport_dirty(self : SceneGraph) -> Unit {
  self.full_viewport_all_planes = true
}

///|
/// Marks the full viewport dirty for `plane` only on the next flush, even if
/// `plane` currently has no live nodes or was just emptied.
pub fn SceneGraph::mark_plane_full_viewport_dirty(
  self : SceneGraph,
  plane : Int32,
) -> Unit {
  self.plane_tracker(plane).mark_full_viewport()
}

///|
/// Returns `true` when there are uncommitted scene mutations or pending damage
/// waiting for `flush_frame` / `flush_frame_by_plane`.
pub fn SceneGraph::is_dirty(self : SceneGraph) -> Bool {
  if !self.dirty_nodes.is_empty() ||
    !self.dirty_subtree_bounds_ancestors.is_empty() ||
    !self.dirty_subtree_planes_ancestors.is_empty() ||
    !self.pending_detached.is_empty() ||
    self.full_viewport_all_planes {
    return true
  }
  let mut has_plane_damage = false
  self.plane_damages.each(fn(_plane, tracker) {
    if !tracker.is_empty() || tracker.is_full_viewport() {
      has_plane_damage = true
    }
  })
  has_plane_damage
}

///|
/// Returns the number of nodes whose world transforms, clip boxes, or
/// visibility were recomputed during the most recent `flush_frame`.
pub fn SceneGraph::last_flush_recomputed_nodes(self : SceneGraph) -> Int32 {
  self.last_recomputed_nodes
}

///|
/// Queries the internal `SpatialIndex` for all live rendered nodes whose
/// committed `rendered_world_aabb` contains `point`.
pub fn SceneGraph::query_point(
  self : SceneGraph,
  point : @math.Vec2,
) -> Array[@math.SceneNodeId] {
  self.spatial.query_point(point)
}

///|
/// Iterates over all live rendered nodes whose committed `rendered_world_aabb`
/// contains `point`.
pub fn SceneGraph::query_point_each(
  self : SceneGraph,
  point : @math.Vec2,
  visit : (@math.SceneNodeId) -> Unit,
) -> Unit {
  self.spatial.query_point_each(point, visit)
}

///|
/// Queries the internal `SpatialIndex` for all live rendered nodes whose
/// committed `rendered_world_aabb` intersects `rect`.
pub fn SceneGraph::query_rect(
  self : SceneGraph,
  rect : @math.Rect,
) -> Array[@math.SceneNodeId] {
  self.spatial.query_rect(rect)
}

///|
/// Iterates over all live rendered nodes whose committed `rendered_world_aabb`
/// intersects `rect`.
pub fn SceneGraph::query_rect_each(
  self : SceneGraph,
  rect : @math.Rect,
  visit : (@math.SceneNodeId) -> Unit,
) -> Unit {
  self.spatial.query_rect_each(rect, visit)
}

///|
/// Returns the number of non-empty nodes currently indexed in `SpatialIndex`.
pub fn SceneGraph::spatial_index_count(self : SceneGraph) -> Int32 {
  self.spatial.active_count()
}

///|
/// Validates all internal AABB tree invariants of `SpatialIndex`.
pub fn SceneGraph::validate_spatial_invariants(self : SceneGraph) -> Bool {
  self.spatial.validate_invariants()
}
