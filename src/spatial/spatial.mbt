///|
/// Bounded multi-rect damage tracker. Merges overlapping or near-adjacent
/// regions while keeping distant disjoint updates (e.g. a top-left blinking
/// caret and a bottom-right status spinner on a 4K window) separate so they
/// never degenerate into a full-screen redraw.
pub struct DamageTracker {
  priv regions : Array[@math.Rect]
  merge_slop_area : Double
}

///|
pub fn DamageTracker::new(merge_slop_area? : Double = 256.0) -> DamageTracker {
  { regions: [], merge_slop_area }
}

///|
pub fn DamageTracker::record_damage(
  self : DamageTracker,
  rect : @math.Rect,
) -> Unit {
  if rect.is_empty() {
    return
  }
  let mut candidate = rect
  let mut merged = true
  while merged {
    merged = false
    let mut i = 0
    while i < self.regions.length() {
      let existing = self.regions[i]
      let u = existing.union(candidate)
      if existing.intersects(candidate) ||
        u.area() <= existing.area() + candidate.area() + self.merge_slop_area {
        candidate = u
        ignore(self.regions.remove(i))
        merged = true
      } else {
        i += 1
      }
    }
  }
  self.regions.push(candidate)
}

///|
/// Flushes dirty nodes and unmounted tombstones from `scene`, clips each region
/// against optional `viewport`, and returns the minimal list of dirty rects
/// (empty array on static frames -> L3/L4 skips GPU rasterization).
pub fn DamageTracker::sync_and_flush(
  self : DamageTracker,
  scene : @scene.SceneGraph,
  viewport? : @math.Rect,
) -> Array[@math.Rect] {
  scene.flush_frame_damage(r => self.record_damage(r))
  let out : Array[@math.Rect] = []
  for i = 0; i < self.regions.length(); i = i + 1 {
    let r = match viewport {
      Some(vp) => self.regions[i].intersection(vp)
      None => self.regions[i]
    }
    if !r.is_empty() {
      out.push(r)
    }
  }
  self.regions.clear()
  out
}
