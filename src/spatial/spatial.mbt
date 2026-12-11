///|
/// Accumulates old & new world-space AABBs of mutated scene nodes so static
/// frames incur zero GPU rasterization and partial updates redraw minimal
/// bounding regions.
pub struct DamageTracker {
  priv pending : Array[@math.Rect]
}

///|
pub fn DamageTracker::new() -> DamageTracker {
  { pending: [] }
}

///|
pub fn DamageTracker::record_damage(
  self : DamageTracker,
  rect : @math.Rect,
) -> Unit {
  if rect.width > 0.0 && rect.height > 0.0 {
    self.pending.push(rect)
  }
}

///|
pub fn DamageTracker::record_node_damage(
  self : DamageTracker,
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
) -> Unit {
  match scene.local_rect(node) {
    Some(r) => self.record_damage(r)
    None => ()
  }
}

///|
pub fn DamageTracker::flush_merged(self : DamageTracker) -> @math.Rect? {
  if self.pending.is_empty() {
    return None
  }
  let mut acc = self.pending[0]
  for i = 1; i < self.pending.length(); i = i + 1 {
    acc = acc.union(self.pending[i])
  }
  self.pending.clear()
  Some(acc)
}
