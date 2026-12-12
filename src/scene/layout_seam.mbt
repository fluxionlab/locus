///|
fn normalize_baseline(baseline : Double?) -> Double? {
  match baseline {
    None => None
    Some(v) =>
      if !v.is_finite() {
        None
      } else if v == 0.0 {
        Some(0.0)
      } else {
        Some(v)
      }
  }
}

///|
/// Constructs a cross-repo `LayoutUpdate` addressed to a live `SceneNodeId`
/// (packed into its generational 64-bit `user_tag`).
pub fn LayoutUpdate::for_node(
  id : @math.SceneNodeId,
  rect : @math.Rect,
  content_size? : @math.Size,
  first_baseline? : Double?,
  shaped_text? : @primitive.ShapedTextId,
) -> LayoutUpdate {
  LayoutUpdate::for_user_tag(
    id.to_u64(),
    rect,
    content_size?,
    first_baseline?,
    shaped_text?,
  )
}

///|
/// Constructs a cross-repo `LayoutUpdate` addressed by a raw 64-bit
/// generational `user_tag` (`SceneNodeId::to_u64()`).
///
/// Non-finite `first_baseline` values are normalized to `None`.
pub fn LayoutUpdate::for_user_tag(
  user_tag : UInt64,
  rect : @math.Rect,
  content_size? : @math.Size,
  first_baseline? : Double?,
  shaped_text? : @primitive.ShapedTextId,
) -> LayoutUpdate {
  let norm_baseline = match first_baseline {
    None => None
    Some(b) => Some(normalize_baseline(b))
  }
  { user_tag, rect, content_size, first_baseline: norm_baseline, shaped_text, }
}

///|
/// Returns the 64-bit generational `user_tag` targeted by this layout update.
pub fn LayoutUpdate::user_tag(self : LayoutUpdate) -> UInt64 {
  self.user_tag
}

///|
/// Returns the unscrolled parent-relative layout box in this update.
pub fn LayoutUpdate::rect(self : LayoutUpdate) -> @math.Rect {
  self.rect
}

///|
/// Returns the optional content overflow size in this update.
pub fn LayoutUpdate::content_size(self : LayoutUpdate) -> @math.Size? {
  self.content_size
}

///|
/// Returns the optional first-line baseline instruction in this update:
/// `None` leaves the node's baseline unchanged; `Some(None)` clears it;
/// `Some(Some(y))` sets it to `y`.
pub fn LayoutUpdate::first_baseline(self : LayoutUpdate) -> Double?? {
  self.first_baseline
}

///|
/// Returns the optional shaped text handle in this update.
pub fn LayoutUpdate::shaped_text(
  self : LayoutUpdate,
) -> @primitive.ShapedTextId? {
  self.shaped_text
}

///|
/// Updates `id`'s content overflow size (used by scrollbars and virtual lists).
/// Short-circuits on equality.
pub fn SceneGraph::set_content_size(
  self : SceneGraph,
  id : @math.SceneNodeId,
  size : @math.Size,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.content_size == size {
    return true
  }
  slot.content_size = size
  true
}

///|
/// Updates `id`'s first-line baseline offset (normalizing non-finite values to
/// `None`). Marks `DIRTY_VISUAL` when changed and short-circuits on equality.
pub fn SceneGraph::set_first_baseline(
  self : SceneGraph,
  id : @math.SceneNodeId,
  baseline : Double?,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  let norm = normalize_baseline(baseline)
  if slot.first_baseline == norm {
    return true
  }
  slot.first_baseline = norm
  self.mark_dirty(id, DIRTY_VISUAL)
  true
}

///|
/// Every slot with a valid ID contributes one reference, even while detached.
/// Only replacement and destruction release that reference.
fn SceneGraph::release_shaped_text(self : SceneGraph, slot : NodeSlot) -> Unit {
  let old = slot.shaped_text
  if old.is_none() {
    return
  }
  let count = self.shaped_text_refs[old]
  if count == 1 {
    self.shaped_text_refs.remove(old)
    self.retired_shaped_texts.set(old, ())
  } else {
    self.shaped_text_refs.set(old, count - 1)
  }
  slot.shaped_text = @primitive.ShapedTextId::none()
}

///|
/// Replaces or clears `id`'s shaped text and marks changed visuals dirty.
/// The last local release queues a retirement. Acquiring the ID again before
/// draining cancels that retirement, including transfers between nodes.
pub fn SceneGraph::set_shaped_text(
  self : SceneGraph,
  id : @math.SceneNodeId,
  shaped_text : @primitive.ShapedTextId,
) -> Bool {
  let slot = match self.writable_slot(id) {
    None => return false
    Some(s) => s
  }
  if slot.shaped_text == shaped_text {
    return true
  }
  self.release_shaped_text(slot)
  if shaped_text.is_valid() {
    self.retired_shaped_texts.remove(shaped_text)
    self.shaped_text_refs.update_or_default(shaped_text, 1, count => count + 1)
    slot.shaped_text = shaped_text
  }
  self.mark_dirty(id, DIRTY_VISUAL)
  true
}

///|
/// Applies a layout result (`rect`, plus optional `content_size`,
/// `first_baseline`, and `shaped_text`) directly to `id`.
///
/// Returns `false` without changing state or the retirement queue during
/// graph disposal or when `id` is invalid or stale.
pub fn SceneGraph::apply_layout(
  self : SceneGraph,
  id : @math.SceneNodeId,
  rect : @math.Rect,
  content_size? : @math.Size,
  first_baseline? : Double?,
  shaped_text? : @primitive.ShapedTextId,
) -> Bool {
  if self.disposing || !self.arena.contains(id) {
    return false
  }
  ignore(self.set_rect(id, rect))
  match content_size {
    Some(sz) => ignore(self.set_content_size(id, sz))
    None => ()
  }
  match first_baseline {
    Some(fb) => ignore(self.set_first_baseline(id, fb))
    None => ()
  }
  match shaped_text {
    Some(st) => ignore(self.set_shaped_text(id, st))
    None => ()
  }
  true
}

///|
/// Applies a cross-repo layout result addressed by a 64-bit generational
/// `user_tag` (`SceneNodeId::to_u64()`).
///
/// Unpacks via `SceneNodeId::from_u64` and validates generation against the
/// `GenArena`, rejecting same-frame slot-reuse ABA stale tags with `false` and
/// zero side effects on live nodes or the `ShapedTextId` retirement queue.
pub fn SceneGraph::apply_layout_by_user_tag(
  self : SceneGraph,
  user_tag : UInt64,
  rect : @math.Rect,
  content_size? : @math.Size,
  first_baseline? : Double?,
  shaped_text? : @primitive.ShapedTextId,
) -> Bool {
  let id = @math.SceneNodeId::from_u64(user_tag)
  if !id.is_valid() {
    return false
  }
  self.apply_layout(id, rect, content_size?, first_baseline?, shaped_text?)
}

///|
/// Applies a batch of cross-repo `LayoutUpdate` records in order, skipping any
/// invalid or stale ABA `user_tag` entries, and returns the count of applied
/// updates.
pub fn SceneGraph::apply_layout_batch(
  self : SceneGraph,
  updates : Array[LayoutUpdate],
) -> Int32 {
  let mut applied : Int32 = 0
  for i = 0; i < updates.length(); i = i + 1 {
    let u = updates[i]
    if self.apply_layout_by_user_tag(
        u.user_tag,
        u.rect,
        content_size?=u.content_size,
        first_baseline?=u.first_baseline,
        shaped_text?=u.shaped_text,
      ) {
      applied = applied + 1
    }
  }
  applied
}

///|
/// Returns each ID this graph has stopped holding once, in final release order.
/// Drain after `dispose()` too. L3 may reclaim or reuse an ID only after commit
/// and once all trees, scenes, native views and in-flight frames have let go.
pub fn SceneGraph::drain_retired_shaped_texts(
  self : SceneGraph,
) -> Array[@primitive.ShapedTextId] {
  if self.retired_shaped_texts.is_empty() {
    return []
  }
  let out = self.retired_shaped_texts.keys().to_array()
  self.retired_shaped_texts = Map([])
  out
}

///|
/// Returns the number of distinct pending local retirements.
pub fn SceneGraph::retired_shaped_text_count(self : SceneGraph) -> Int32 {
  self.retired_shaped_texts.length()
}
