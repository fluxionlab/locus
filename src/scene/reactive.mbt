///|
fn get_value_binding(
  slot : NodeSlot,
  kind : ValueBindingKind,
) -> ValueBindingSlot? {
  match kind {
    Visual => slot.bind_visual
    LocalTransform => slot.bind_local_transform
    TransformOrigin => slot.bind_transform_origin
    Rect => slot.bind_rect
    ScrollOffset => slot.bind_scroll_offset
    Visible => slot.bind_visible
    ZIndex => slot.bind_z_index
    Plane => slot.bind_plane
  }
}

///|
fn set_value_binding(
  slot : NodeSlot,
  kind : ValueBindingKind,
  binding : ValueBindingSlot?,
) -> Unit {
  match kind {
    Visual => slot.bind_visual = binding
    LocalTransform => slot.bind_local_transform = binding
    TransformOrigin => slot.bind_transform_origin = binding
    Rect => slot.bind_rect = binding
    ScrollOffset => slot.bind_scroll_offset = binding
    Visible => slot.bind_visible = binding
    ZIndex => slot.bind_z_index = binding
    Plane => slot.bind_plane = binding
  }
}

///|
fn SceneGraph::collect_value_binding_for_teardown(
  self : SceneGraph,
  binding : ValueBindingSlot?,
  effects : Array[@delta_core.EffectHandle],
  scopes : Array[@delta_core.ScopeId],
) -> Unit {
  match binding {
    None => ()
    Some(vb) => {
      self.active_value_bindings = self.active_value_bindings - 1
      effects.push(vb.effect)
      match vb.bind_scope_id {
        Some(sid) => scopes.push(sid)
        None => ()
      }
    }
  }
}

///|
fn SceneGraph::collect_slot_bindings_for_teardown(
  self : SceneGraph,
  slot : NodeSlot,
  effects : Array[@delta_core.EffectHandle],
  subs : Array[@delta_patch.PatchSubscription],
  scopes : Array[@delta_core.ScopeId],
) -> Unit {
  let b_vis = slot.bind_visual
  slot.bind_visual = None
  self.collect_value_binding_for_teardown(b_vis, effects, scopes)

  let b_tr = slot.bind_local_transform
  slot.bind_local_transform = None
  self.collect_value_binding_for_teardown(b_tr, effects, scopes)

  let b_org = slot.bind_transform_origin
  slot.bind_transform_origin = None
  self.collect_value_binding_for_teardown(b_org, effects, scopes)

  let b_rect = slot.bind_rect
  slot.bind_rect = None
  self.collect_value_binding_for_teardown(b_rect, effects, scopes)

  let b_scroll = slot.bind_scroll_offset
  slot.bind_scroll_offset = None
  self.collect_value_binding_for_teardown(b_scroll, effects, scopes)

  let b_visible = slot.bind_visible
  slot.bind_visible = None
  self.collect_value_binding_for_teardown(b_visible, effects, scopes)

  let b_z = slot.bind_z_index
  slot.bind_z_index = None
  self.collect_value_binding_for_teardown(b_z, effects, scopes)

  let b_plane = slot.bind_plane
  slot.bind_plane = None
  self.collect_value_binding_for_teardown(b_plane, effects, scopes)

  match slot.bind_children {
    None => ()
    Some(lb) => {
      slot.bind_children = None
      self.active_list_bindings = self.active_list_bindings - 1
      subs.push(lb.subscription)
      match lb.bind_scope_id {
        Some(sid) => scopes.push(sid)
        None => ()
      }
    }
  }
}

///|
fn SceneGraph::detach_value_binding_from_slot(
  self : SceneGraph,
  slot : NodeSlot,
  kind : ValueBindingKind,
) -> Bool {
  match get_value_binding(slot, kind) {
    None => false
    Some(vb) => {
      set_value_binding(slot, kind, None)
      self.active_value_bindings = self.active_value_bindings - 1
      vb.effect.dispose()
      match vb.bind_scope_id {
        Some(sid) => self.rt.dispose_scope(sid)
        None => ()
      }
      true
    }
  }
}

///|
fn SceneGraph::release_value_binding_by_token(
  self : SceneGraph,
  id : @math.SceneNodeId,
  kind : ValueBindingKind,
  token : Int32,
) -> Unit {
  match self.arena.get(id) {
    None => ()
    Some(slot) =>
      match get_value_binding(slot, kind) {
        Some(vb) if vb.token == token => {
          set_value_binding(slot, kind, None)
          self.active_value_bindings = self.active_value_bindings - 1
          vb.effect.dispose()
          match vb.bind_scope_id {
            Some(sid) => self.rt.dispose_scope(sid)
            None => ()
          }
        }
        _ => ()
      }
  }
}

///|
fn SceneGraph::unbind_value(
  self : SceneGraph,
  id : @math.SceneNodeId,
  kind : ValueBindingKind,
) -> Bool {
  match self.arena.get(id) {
    None => false
    Some(slot) => self.detach_value_binding_from_slot(slot, kind)
  }
}

///|
fn SceneGraph::alloc_binding_token(self : SceneGraph) -> Int32 {
  let token = self.next_binding_token
  self.next_binding_token = token + 1
  token
}

///|
fn[T] SceneGraph::bind_value(
  self : SceneGraph,
  id : @math.SceneNodeId,
  kind : ValueBindingKind,
  scheduler : &@delta_core.Scheduler?,
  scope : @delta_core.OwnerScope?,
  getter : () -> T,
  setter : (SceneGraph, @math.SceneNodeId, T) -> Bool,
) -> Bool {
  let existing_slot = match self.arena.get(id) {
    None => return false
    Some(s) => s
  }
  let (scope_ok, bind_scope) = self.resolve_child_scope(scope)
  if !scope_ok {
    return false
  }
  let epoch = self.dispose_epoch
  // Disposing the old effect can run user cleanup before the new getter.
  if self.detach_value_binding_from_slot(existing_slot, kind) {
    if bind_scope is Some(bs) && !bs.is_alive() {
      return false
    }
    if self.dispose_epoch != epoch || !self.arena.contains(id) {
      if bind_scope is Some(bs) {
        bs.dispose()
      }
      return false
    }
  }
  let token = self.alloc_binding_token()
  let start = fn() {
    @delta_core.autorun_with_options(self.rt, scheduler?, fn(_ctx) {
      if self.dispose_epoch == epoch {
        let value = getter()
        // The getter can dispose the graph and immediately reuse the root.
        if self.dispose_epoch == epoch {
          ignore(setter(self, id, value))
        }
      }
    })
  }
  let eff = match bind_scope {
    Some(bs) => self.rt.with_scope(bs, start)
    None => self.rt.without_owner(start)
  }
  // The getter can rebind this property. Run that binding's cleanup before
  // the final liveness checks, as it too may remove the node or the owner.
  if self.dispose_epoch == epoch && eff.is_alive() {
    ignore(self.detach_value_binding_from_slot(existing_slot, kind))
  }
  let scope_still_alive = match bind_scope {
    Some(bs) => bs.is_alive()
    None => true
  }
  match self.arena.get(id) {
    Some(slot) if self.dispose_epoch == epoch &&
      scope_still_alive &&
      eff.is_alive() &&
      get_value_binding(slot, kind) is None => {
      let bsid = bind_scope.map(bs => bs.id())
      set_value_binding(
        slot,
        kind,
        Some({ token, effect: eff, bind_scope_id: bsid, }),
      )
      self.active_value_bindings = self.active_value_bindings + 1
      match bind_scope {
        Some(bs) =>
          bs.on_cleanup(() => {
            self.release_value_binding_by_token(id, kind, token)
          })
        None => ()
      }
      true
    }
    _ => {
      eff.dispose()
      match bind_scope {
        Some(bs) => bs.dispose()
        None => ()
      }
      false
    }
  }
}

///|
/// Reactively binds `id`'s `NodeVisual` to a trackable getter closure
/// (compatible with `Atom`, `Computed`, and inline derived expressions).
///
/// Synchronizes the initial value immediately, short-circuits equal values,
/// replaces any previous visual binding idempotently, and attaches to `scope`
/// or the current collecting owner. Returns `false` before evaluating the
/// getter or unbinding if the node is invalid or an explicit owner is
/// inactive or belongs to a different runtime.
pub fn SceneGraph::bind_visual(
  self : SceneGraph,
  id : @math.SceneNodeId,
  getter : () -> @primitive.NodeVisual,
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  self.bind_value(id, Visual, scheduler, scope, getter, SceneGraph::set_visual)
}

///|
/// Unbinds `id`'s reactive `NodeVisual` binding if present.
pub fn SceneGraph::unbind_visual(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.unbind_value(id, Visual)
}

///|
/// Reactively binds `id`'s local 2D affine transform (`Transform2D`) to a
/// trackable getter closure.
pub fn SceneGraph::bind_local_transform(
  self : SceneGraph,
  id : @math.SceneNodeId,
  getter : () -> @math.Transform2D,
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  self.bind_value(
    id,
    LocalTransform,
    scheduler,
    scope,
    getter,
    SceneGraph::set_local_transform,
  )
}

///|
/// Unbinds `id`'s reactive local transform binding if present.
pub fn SceneGraph::unbind_local_transform(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.unbind_value(id, LocalTransform)
}

///|
/// Reactively binds `id`'s transform anchor origin (`Vec2`) to a trackable
/// getter closure.
pub fn SceneGraph::bind_transform_origin(
  self : SceneGraph,
  id : @math.SceneNodeId,
  getter : () -> @math.Vec2,
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  self.bind_value(
    id,
    TransformOrigin,
    scheduler,
    scope,
    getter,
    SceneGraph::set_transform_origin,
  )
}

///|
/// Unbinds `id`'s reactive transform origin binding if present.
pub fn SceneGraph::unbind_transform_origin(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.unbind_value(id, TransformOrigin)
}

///|
/// Reactively binds `id`'s unscrolled parent-relative layout box (`Rect`) to a
/// trackable getter closure.
pub fn SceneGraph::bind_rect(
  self : SceneGraph,
  id : @math.SceneNodeId,
  getter : () -> @math.Rect,
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  self.bind_value(id, Rect, scheduler, scope, getter, SceneGraph::set_rect)
}

///|
/// Unbinds `id`'s reactive layout box binding if present.
pub fn SceneGraph::unbind_rect(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.unbind_value(id, Rect)
}

///|
/// Reactively binds `id`'s scroll offset (`Vec2`) to a trackable getter
/// closure (affecting only `W_children` and descendants).
pub fn SceneGraph::bind_scroll_offset(
  self : SceneGraph,
  id : @math.SceneNodeId,
  getter : () -> @math.Vec2,
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  self.bind_value(
    id,
    ScrollOffset,
    scheduler,
    scope,
    getter,
    SceneGraph::set_scroll_offset,
  )
}

///|
/// Unbinds `id`'s reactive scroll offset binding if present.
pub fn SceneGraph::unbind_scroll_offset(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.unbind_value(id, ScrollOffset)
}

///|
/// Reactively binds `id`'s local visibility (`Bool`) to a trackable getter
/// closure.
pub fn SceneGraph::bind_visible(
  self : SceneGraph,
  id : @math.SceneNodeId,
  getter : () -> Bool,
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  self.bind_value(
    id,
    Visible,
    scheduler,
    scope,
    getter,
    SceneGraph::set_visible,
  )
}

///|
/// Unbinds `id`'s reactive visibility binding if present.
pub fn SceneGraph::unbind_visible(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.unbind_value(id, Visible)
}

///|
/// Reactively binds `id`'s stacking order (`z_index : Int32`) to a trackable
/// getter closure.
pub fn SceneGraph::bind_z_index(
  self : SceneGraph,
  id : @math.SceneNodeId,
  getter : () -> Int32,
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  self.bind_value(id, ZIndex, scheduler, scope, getter, SceneGraph::set_z_index)
}

///|
/// Unbinds `id`'s reactive `z_index` binding if present.
pub fn SceneGraph::unbind_z_index(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.unbind_value(id, ZIndex)
}

///|
/// Reactively binds `id`'s render plane override (`Int32?`) to a trackable
/// getter closure.
pub fn SceneGraph::bind_plane(
  self : SceneGraph,
  id : @math.SceneNodeId,
  getter : () -> Int32?,
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  self.bind_value(id, Plane, scheduler, scope, getter, SceneGraph::set_plane)
}

///|
/// Unbinds `id`'s reactive render plane binding if present.
pub fn SceneGraph::unbind_plane(
  self : SceneGraph,
  id : @math.SceneNodeId,
) -> Bool {
  self.unbind_value(id, Plane)
}

///|
fn SceneGraph::detach_list_binding_from_slot(
  self : SceneGraph,
  slot : NodeSlot,
) -> Bool {
  match slot.bind_children {
    None => false
    Some(lb) => {
      slot.bind_children = None
      self.active_list_bindings = self.active_list_bindings - 1
      lb.subscription.dispose()
      match lb.bind_scope_id {
        Some(sid) => self.rt.dispose_scope(sid)
        None => ()
      }
      true
    }
  }
}

///|
fn SceneGraph::release_list_binding_by_token(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  token : Int32,
) -> Unit {
  match self.arena.get(parent) {
    None => ()
    Some(slot) =>
      match slot.bind_children {
        Some(lb) if lb.token == token => {
          slot.bind_children = None
          self.active_list_bindings = self.active_list_bindings - 1
          lb.subscription.dispose()
          match lb.bind_scope_id {
            Some(sid) => self.rt.dispose_scope(sid)
            None => ()
          }
        }
        _ => ()
      }
  }
}

///|
fn SceneGraph::is_valid_child_candidate(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  child : @math.SceneNodeId,
) -> Bool {
  if child == self.root_id || child == parent {
    return false
  }
  if !self.arena.contains(child) {
    return false
  }
  !self.is_ancestor_of(child, parent)
}

///|
fn SceneGraph::detach_all_children(
  self : SceneGraph,
  parent : @math.SceneNodeId,
) -> Unit {
  let pslot = match self.arena.get(parent) {
    None => return
    Some(s) => s
  }
  if pslot.children.is_empty() {
    return
  }
  for i = 0; i < pslot.children.length(); i = i + 1 {
    let cid = pslot.children[i]
    match self.arena.get(cid) {
      Some(cslot) => {
        cslot.parent = @math.SceneNodeId::none()
        if !cslot.in_pending_detached {
          cslot.in_pending_detached = true
          self.pending_detached.push(cid)
        }
      }
      None => ()
    }
  }
  pslot.children.clear()
  pslot.children_epoch = pslot.children_epoch + 1
  self.enqueue_subtree_shrink(parent)
  self.enqueue_subtree_planes(parent)
}

///|
fn SceneGraph::sync_children_diff(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  desired : Array[@math.SceneNodeId],
) -> Unit {
  let pslot = match self.arena.get(parent) {
    None => return
    Some(s) => s
  }
  if desired.is_empty() {
    self.detach_all_children(parent)
    return
  }
  let desired_set : Map[@math.SceneNodeId, Bool] = Map([])
  for i = 0; i < desired.length(); i = i + 1 {
    desired_set.set(desired[i], true)
  }
  let to_detach : Array[@math.SceneNodeId] = []
  for i = 0; i < pslot.children.length(); i = i + 1 {
    let cid = pslot.children[i]
    if !desired_set.contains(cid) {
      to_detach.push(cid)
    }
  }
  for i = 0; i < to_detach.length(); i = i + 1 {
    ignore(self.remove_child(parent, to_detach[i]))
  }
  for i = 0; i < desired.length(); i = i + 1 {
    let cid = desired[i]
    if i < pslot.children.length() && pslot.children[i] == cid {
      continue
    }
    match self.arena.get(cid) {
      None => ()
      Some(cslot) =>
        if cslot.parent == parent {
          let mut old_idx : Int32 = -1
          for j = i + 1; j < pslot.children.length(); j = j + 1 {
            if pslot.children[j] == cid {
              old_idx = j
              break
            }
          }
          if old_idx >= 0 {
            ignore(pslot.children.remove(old_idx))
            pslot.children.insert(i, cid)
            pslot.children_epoch = pslot.children_epoch + 1
            self.mark_dirty(cid, DIRTY_ORDER)
          }
        } else {
          ignore(self.insert_child(parent, i, cid))
        }
    }
  }
}

///|
fn SceneGraph::reconcile_children_from_raw(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  raw_items : Array[@math.SceneNodeId],
) -> Bool {
  let seen : Map[@math.SceneNodeId, Bool] = Map([])
  let desired : Array[@math.SceneNodeId] = Array(capacity=raw_items.length())
  for i = 0; i < raw_items.length(); i = i + 1 {
    let cid = raw_items[i]
    if !seen.contains(cid) && self.is_valid_child_candidate(parent, cid) {
      seen.set(cid, true)
      desired.push(cid)
    }
  }
  self.sync_children_diff(parent, desired)
  desired.length() == raw_items.length()
}

///|
fn apply_splice_to_raw(
  raw : Array[@math.SceneNodeId],
  start : Int32,
  delete_count : Int32,
  inserted : Array[@math.SceneNodeId],
) -> (Int32, Int32) {
  let len = raw.length()
  let s = if start < 0 { 0 } else if start > len { len } else { start }
  let max_del = len - s
  let del = if delete_count < 0 {
    0
  } else if delete_count > max_del {
    max_del
  } else {
    delete_count
  }
  let ins_len = inserted.length()
  if del == 0 && s == len {
    for i = 0; i < ins_len; i = i + 1 {
      raw.push(inserted[i])
    }
    return (s, del)
  }
  if del == ins_len {
    for i = 0; i < ins_len; i = i + 1 {
      raw[s + i] = inserted[i]
    }
    return (s, del)
  }
  let tail_start = s + del
  let tail_len = len - tail_start
  let new_len = len - del + ins_len
  if new_len > len {
    let grow = new_len - len
    for _i = 0; _i < grow; _i = _i + 1 {
      raw.push(@math.SceneNodeId::none())
    }
    let mut k = tail_len - 1
    while k >= 0 {
      raw[s + ins_len + k] = raw[tail_start + k]
      k = k - 1
    }
    for i = 0; i < ins_len; i = i + 1 {
      raw[s + i] = inserted[i]
    }
  } else {
    for i = 0; i < ins_len; i = i + 1 {
      raw[s + i] = inserted[i]
    }
    for k = 0; k < tail_len; k = k + 1 {
      raw[s + ins_len + k] = raw[tail_start + k]
    }
    let shrink = len - new_len
    for _i = 0; _i < shrink; _i = _i + 1 {
      ignore(raw.pop())
    }
  }
  (s, del)
}

///|
fn SceneGraph::can_fast_path_splice(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  pslot : NodeSlot,
  s : Int32,
  del : Int32,
  deleted : Array[@math.SceneNodeId],
  inserted : Array[@math.SceneNodeId],
) -> Bool {
  if deleted.length() != del {
    return false
  }
  for i = 0; i < del; i = i + 1 {
    if pslot.children[s + i] != deleted[i] {
      return false
    }
  }
  if inserted.is_empty() {
    return true
  }
  let seen_ins : Map[@math.SceneNodeId, Bool] = Map([])
  for i = 0; i < inserted.length(); i = i + 1 {
    let cid = inserted[i]
    if seen_ins.contains(cid) || !self.is_valid_child_candidate(parent, cid) {
      return false
    }
    seen_ins.set(cid, true)
    match self.arena.get(cid) {
      None => return false
      Some(cslot) =>
        // If `cid` is already a child of `parent` (including overlap with `deleted`
        // or duplicate of another surviving sibling), use diff reconcile so surviving
        // siblings are never detached.
        if cslot.parent == parent {
          return false
        }
    }
  }
  true
}

///|
fn SceneGraph::apply_children_patch(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  raw_items : Array[@math.SceneNodeId],
  aligned : Ref[Bool],
  expected_epoch : Ref[Int32],
  patch : @delta_patch.ListPatch[@math.SceneNodeId],
) -> Unit {
  let pslot = match self.arena.get(parent) {
    None => return
    Some(s) => s
  }
  match patch {
    Splice(start~, delete_count~, deleted~, inserted~) => {
      let old_raw_len = raw_items.length()
      let was_aligned = aligned.val &&
        pslot.children_epoch == expected_epoch.val &&
        pslot.children.length() == old_raw_len
      let (s, del) = apply_splice_to_raw(
        raw_items, start, delete_count, inserted,
      )
      if was_aligned &&
        self.can_fast_path_splice(parent, pslot, s, del, deleted, inserted) {
        for i = 0; i < del; i = i + 1 {
          ignore(self.remove_child(parent, deleted[i]))
        }
        for i = 0; i < inserted.length(); i = i + 1 {
          ignore(self.insert_child(parent, s + i, inserted[i]))
        }
        aligned.val = true
      } else {
        aligned.val = self.reconcile_children_from_raw(parent, raw_items)
      }
      expected_epoch.val = pslot.children_epoch
    }
    SetAt(index~, old_value~, new_value~) => {
      if old_value == new_value {
        return
      }
      let old_raw_len = raw_items.length()
      let was_aligned = aligned.val &&
        pslot.children_epoch == expected_epoch.val &&
        pslot.children.length() == old_raw_len
      if index >= 0 && index < raw_items.length() {
        raw_items[index] = new_value
      }
      let fast_ok = was_aligned &&
        index >= 0 &&
        index < pslot.children.length() &&
        pslot.children[index] == old_value &&
        self.is_valid_child_candidate(parent, new_value) &&
        (match self.arena.get(new_value) {
          Some(cslot) => cslot.parent != parent
          None => false
        })
      if fast_ok {
        ignore(self.remove_child(parent, old_value))
        ignore(self.insert_child(parent, index, new_value))
        aligned.val = true
      } else {
        aligned.val = self.reconcile_children_from_raw(parent, raw_items)
      }
      expected_epoch.val = pslot.children_epoch
    }
    Reorder(info) => {
      if info.moved_count == 0 {
        return
      }
      let was_aligned = aligned.val &&
        pslot.children_epoch == expected_epoch.val &&
        pslot.children.length() == raw_items.length()
      info.apply_to_array(raw_items)
      if was_aligned {
        info.apply_to_array(pslot.children)
        pslot.children_epoch = pslot.children_epoch + 1
        info.for_each_moved_dest(fn(dest_idx) {
          if dest_idx >= 0 && dest_idx < pslot.children.length() {
            self.mark_dirty(pslot.children[dest_idx], DIRTY_ORDER)
          }
        })
        aligned.val = true
      } else {
        aligned.val = self.reconcile_children_from_raw(parent, raw_items)
      }
      expected_epoch.val = pslot.children_epoch
    }
    ReplaceAll(old_items~, new_items~) => {
      ignore(old_items)
      raw_items.clear()
      for i = 0; i < new_items.length(); i = i + 1 {
        raw_items.push(new_items[i])
      }
      aligned.val = self.reconcile_children_from_raw(parent, raw_items)
      expected_epoch.val = pslot.children_epoch
    }
    Clear(deleted~) => {
      ignore(deleted)
      raw_items.clear()
      self.detach_all_children(parent)
      aligned.val = true
      expected_epoch.val = pslot.children_epoch
    }
  }
}

///|
/// Reactively binds `parent`'s child list to an `@delta_list.RxList[SceneNodeId]`
/// via incremental `ListPatch` consumption (`Splice`, `SetAt`, `Reorder`,
/// `ReplaceAll`, `Clear`).
///
/// - Returns `false` for an invalid parent, disposed list, or inactive or
///   foreign explicit owner, leaving existing bindings and children intact.
/// - Preserves unaffected surviving siblings without detaching them or
///   triggering redundant transform recomputation.
/// - Removed list entries are only detached (`remove_child`), never destroyed
///   (`remove_node`).
/// - Filters out `root()`, self-cycles, ancestor-cycles, stale/invalid handles,
///   and duplicate entries while maintaining exact raw-list index alignment for
///   subsequent patches.
pub fn SceneGraph::bind_children_list(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  children : @delta_list.RxList[@math.SceneNodeId],
  scheduler? : &@delta_core.Scheduler,
  scope? : @delta_core.OwnerScope,
) -> Bool {
  let existing_slot = match self.arena.get(parent) {
    None => return false
    Some(s) => s
  }
  if !children.is_alive() {
    return false
  }
  let (scope_ok, bind_scope) = self.resolve_child_scope(scope)
  if !scope_ok {
    return false
  }
  ignore(self.detach_list_binding_from_slot(existing_slot))
  let token = self.alloc_binding_token()
  let raw_items = children.peek_array()
  let aligned = Ref(self.reconcile_children_from_raw(parent, raw_items))
  let expected_epoch = Ref(existing_slot.children_epoch)
  let handler = fn(patches : Array[@delta_patch.ListPatch[@math.SceneNodeId]]) {
    match self.arena.get(parent) {
      Some(slot) =>
        match slot.bind_children {
          Some(lb) if lb.token == token =>
            for i = 0; i < patches.length(); i = i + 1 {
              self.apply_children_patch(
                parent,
                raw_items,
                aligned,
                expected_epoch,
                patches[i],
              )
            }
          _ => ()
        }
      None => ()
    }
  }
  let sub = match bind_scope {
    Some(bs) =>
      self.rt.with_scope(bs, () => children.on_change(scheduler?, handler))
    None => self.rt.without_owner(() => children.on_change(scheduler?, handler))
  }
  let scope_still_alive = match bind_scope {
    Some(bs) => bs.is_alive()
    None => true
  }
  match self.arena.get(parent) {
    Some(slot) if scope_still_alive && sub.is_alive() => {
      let bsid = bind_scope.map(bs => bs.id())
      slot.bind_children = Some({
        token,
        subscription: sub,
        bind_scope_id: bsid,
      })
      self.active_list_bindings = self.active_list_bindings + 1
      match bind_scope {
        Some(bs) =>
          bs.on_cleanup(() => self.release_list_binding_by_token(parent, token))
        None => ()
      }
      true
    }
    _ => {
      sub.dispose()
      match bind_scope {
        Some(bs) => bs.dispose()
        None => ()
      }
      false
    }
  }
}

///|
/// Unbinds `parent`'s reactive children-list binding if present.
pub fn SceneGraph::unbind_children_list(
  self : SceneGraph,
  parent : @math.SceneNodeId,
) -> Bool {
  match self.arena.get(parent) {
    None => false
    Some(slot) => self.detach_list_binding_from_slot(slot)
  }
}
