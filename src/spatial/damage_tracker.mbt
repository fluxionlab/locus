///|
const DEFAULT_MAX_RECTS : Int32 = 16

///|
const DEFAULT_BLOAT_LIMIT : Double = 1.25

///|
const DEFAULT_SLACK : Double = 64.0

///|
const MIN_WORK_CAP : Int32 = 32

///|
const MAX_I32 : Int32 = 2147483647

///|
const HALF_MAX_I32 : Int32 = 1073741823

///|
fn sanitize_max_rects(max_rects : Int32) -> Int32 {
  if max_rects < 1 {
    1
  } else {
    max_rects
  }
}

///|
fn sanitize_bloat_limit(bloat_limit : Double) -> Double {
  if !bloat_limit.is_finite() || bloat_limit < 1.0 {
    1.0
  } else {
    bloat_limit
  }
}

///|
fn sanitize_slack(slack : Double) -> Double {
  if !slack.is_finite() || slack <= 0.0 {
    0.0
  } else {
    slack
  }
}

///|
fn compute_work_cap(max_rects : Int32) -> Int32 {
  if max_rects >= HALF_MAX_I32 {
    MAX_I32
  } else {
    max_i32(max_rects * 2, MIN_WORK_CAP)
  }
}

///|
fn raw_area(r : @math.Rect) -> Double {
  if r.is_empty() {
    0.0
  } else {
    r.width() * r.height()
  }
}

///|
fn merge_waste(a : @math.Rect, b : @math.Rect, u : @math.Rect) -> Double {
  let ua = raw_area(u)
  let inter = a.intersection(b)
  let covered = raw_area(a) + raw_area(b) - raw_area(inter)
  let diff = ua - covered
  if !diff.is_finite() {
    ua
  } else if diff < 0.0 {
    0.0
  } else {
    diff
  }
}

///|
fn should_merge(
  a : @math.Rect,
  b : @math.Rect,
  cfg : DamageConfig,
) -> Bool {
  let u = a.union(b)
  if u.is_empty() {
    return false
  }
  if a.intersects(b) || a.contains_rect(b) || b.contains_rect(a) {
    return true
  }
  let ua = raw_area(u)
  if !ua.is_finite() {
    return false
  }
  let threshold = (raw_area(a) + raw_area(b)) * cfg.bloat_limit + cfg.slack
  ua <= threshold
}

///|
fn compare_rect(a : @math.Rect, b : @math.Rect) -> Int32 {
  if a.min_x() < b.min_x() {
    return -1
  }
  if a.min_x() > b.min_x() {
    return 1
  }
  if a.min_y() < b.min_y() {
    return -1
  }
  if a.min_y() > b.min_y() {
    return 1
  }
  if a.max_x() < b.max_x() {
    return -1
  }
  if a.max_x() > b.max_x() {
    return 1
  }
  if a.max_y() < b.max_y() {
    return -1
  }
  if a.max_y() > b.max_y() {
    return 1
  }
  0
}

///|
fn insert_and_coalesce(
  merged : Array[@math.Rect],
  rect : @math.Rect,
  cfg : DamageConfig,
) -> Unit {
  let mut current = rect
  while true {
    let mut best_idx : Int32 = -1
    let mut best_waste : Double = 0.0
    let mut best_union_area : Double = 0.0
    for i = 0; i < merged.length(); i = i + 1 {
      let existing = merged[i]
      if should_merge(existing, current, cfg) {
        let u = existing.union(current)
        let w = merge_waste(existing, current, u)
        let ua = raw_area(u)
        if best_idx < 0 ||
          w < best_waste ||
          (w == best_waste && ua < best_union_area) {
          best_idx = i
          best_waste = w
          best_union_area = ua
        }
      }
    }
    if best_idx < 0 {
      merged.push(current)
      return
    }
    let partner = merged.remove(best_idx)
    current = partner.union(current)
  }
}

///|
fn compress_one_pair(merged : Array[@math.Rect], cfg : DamageConfig) -> Bool {
  let n = merged.length()
  if n < 2 {
    return false
  }
  let mut best_i : Int32 = -1
  let mut best_j : Int32 = -1
  let mut best_waste : Double = 0.0
  let mut best_union_area : Double = 0.0
  for i = 0; i < n; i = i + 1 {
    let a = merged[i]
    for j = i + 1; j < n; j = j + 1 {
      let b = merged[j]
      let u = a.union(b)
      if u.is_empty() {
        continue
      }
      let w = merge_waste(a, b, u)
      let ua = raw_area(u)
      if best_i < 0 ||
        w < best_waste ||
        (w == best_waste && ua < best_union_area) {
        best_i = i
        best_j = j
        best_waste = w
        best_union_area = ua
      }
    }
  }
  if best_i < 0 {
    return false
  }
  let b = merged.remove(best_j)
  let a = merged.remove(best_i)
  insert_and_coalesce(merged, a.union(b), cfg)
  true
}

///|
/// Configuration controlling bounded multi-rectangle damage coalescing.
///
/// All parameters are sanitized at construction time (`max_rects >= 1`,
/// `bloat_limit >= 1.0` finite, `slack >= 0.0` finite with `-0.0` canonicalized
/// to `+0.0`) so `Eq` is never polluted by `NaN` or negative zero.
#valtype
#derive(Eq, Debug)
pub struct DamageConfig {
  priv max_rects : Int32
  priv bloat_limit : Double
  priv slack : Double
}

///|
/// Returns the default coalescing configuration (`max_rects = 16`,
/// `bloat_limit = 1.25`, `slack = 64.0`).
pub fn DamageConfig::default() -> DamageConfig {
  {
    max_rects: DEFAULT_MAX_RECTS,
    bloat_limit: DEFAULT_BLOAT_LIMIT,
    slack: DEFAULT_SLACK,
  }
}

///|
/// Constructs a sanitized `DamageConfig`.
pub fn DamageConfig::new(
  max_rects : Int32,
  bloat_limit : Double,
  slack : Double,
) -> DamageConfig {
  {
    max_rects: sanitize_max_rects(max_rects),
    bloat_limit: sanitize_bloat_limit(bloat_limit),
    slack: sanitize_slack(slack),
  }
}

///|
/// Returns a copy with `max_rects` updated (clamped to `>= 1`).
pub fn DamageConfig::with_max_rects(
  self : DamageConfig,
  max_rects : Int32,
) -> DamageConfig {
  { ..self, max_rects: sanitize_max_rects(max_rects) }
}

///|
/// Returns a copy with `bloat_limit` updated (non-finite or `< 1.0` normalized
/// to `1.0`).
pub fn DamageConfig::with_bloat_limit(
  self : DamageConfig,
  bloat_limit : Double,
) -> DamageConfig {
  { ..self, bloat_limit: sanitize_bloat_limit(bloat_limit) }
}

///|
/// Returns a copy with `slack` updated (non-finite or `<= 0.0` normalized to
/// `0.0`).
pub fn DamageConfig::with_slack(
  self : DamageConfig,
  slack : Double,
) -> DamageConfig {
  { ..self, slack: sanitize_slack(slack) }
}

///|
/// Maximum number of dirty rectangles emitted by `DamageTracker::flush`.
pub fn DamageConfig::max_rects(self : DamageConfig) -> Int32 {
  self.max_rects
}

///|
/// Multiplicative area bloat threshold for controlled merging (`>= 1.0`).
pub fn DamageConfig::bloat_limit(self : DamageConfig) -> Double {
  self.bloat_limit
}

///|
/// Additive area slack in squared logical pixels (`>= 0.0`).
pub fn DamageConfig::slack(self : DamageConfig) -> Double {
  self.slack
}

///|
/// Per-frame bounded multi-rectangle damage accumulator and coalescer.
///
/// Tracks old and new bounds transitions, removal tombstones, ad-hoc dirty
/// rects, and full-viewport invalidations, then emits a deterministic,
/// viewport-clipped, bounded set of dirty rectangles that covers every
/// in-viewport change without collapsing distant micro-updates into a
/// full-screen redraw.
pub struct DamageTracker {
  priv config : DamageConfig
  priv mut pending : Array[@math.Rect]
  priv mut full_viewport : Bool
}

///|
/// Creates an empty `DamageTracker` with the given optional `config` (defaults
/// to `DamageConfig::default()`).
pub fn DamageTracker::new(config? : DamageConfig) -> DamageTracker {
  let cfg = match config {
    Some(c) => c
    None => DamageConfig::default()
  }
  { config: cfg, pending: [], full_viewport: false }
}

///|
/// Returns the active `DamageConfig`.
pub fn DamageTracker::config(self : DamageTracker) -> DamageConfig {
  self.config
}

///|
/// Returns `true` when no pending dirty rectangles and no full-viewport
/// invalidation have been recorded in the current frame.
pub fn DamageTracker::is_empty(self : DamageTracker) -> Bool {
  !self.full_viewport && self.pending.is_empty()
}

///|
/// Returns `true` when `mark_full_viewport()` is currently set for this frame.
pub fn DamageTracker::is_full_viewport(self : DamageTracker) -> Bool {
  self.full_viewport
}

///|
/// Returns the number of queued non-empty dirty rectangles accumulated so far
/// in the current frame.
pub fn DamageTracker::pending_count(self : DamageTracker) -> Int32 {
  self.pending.length()
}

///|
/// Discards all accumulated dirty rectangles and clears the full-viewport flag.
pub fn DamageTracker::clear(self : DamageTracker) -> Unit {
  self.pending.clear()
  self.full_viewport = false
}

///|
/// Records a single dirty rectangle (empty rectangles are ignored).
pub fn DamageTracker::record_dirty_rect(
  self : DamageTracker,
  rect : @math.Rect,
) -> Unit {
  if !rect.is_empty() {
    self.pending.push(rect)
  }
}

///|
/// Records the removal tombstone bounds of an unmounted or hidden node.
pub fn DamageTracker::record_removal(
  self : DamageTracker,
  old_aabb : @math.Rect,
) -> Unit {
  self.record_dirty_rect(old_aabb)
}

///|
/// Records a node bounds transition from `old_aabb` to `new_aabb`.
///
/// `None` and `Some(Rect::empty())` are normalized identically. When the
/// canonical old and new bounds are equal, nothing is recorded (zero-damage
/// short-circuit). Otherwise both non-empty bounds are recorded to prevent
/// ghost pixels on move, resize, show, or hide.
pub fn DamageTracker::record_transition(
  self : DamageTracker,
  old_aabb : @math.Rect?,
  new_aabb : @math.Rect?,
) -> Unit {
  let old_r = match old_aabb {
    Some(r) => r
    None => @math.Rect::empty()
  }
  let new_r = match new_aabb {
    Some(r) => r
    None => @math.Rect::empty()
  }
  if old_r == new_r {
    return
  }
  self.record_dirty_rect(old_r)
  self.record_dirty_rect(new_r)
}

///|
/// Marks the entire viewport dirty for the current frame.
///
/// Existing queued rectangles are preserved so a subsequent `flush()` without
/// a `viewport` still falls back to emitting recorded dirty rectangles rather
/// than losing them.
pub fn DamageTracker::mark_full_viewport(self : DamageTracker) -> Unit {
  self.full_viewport = true
}

///|
/// Commits the current frame's damage, clips to `viewport` when provided,
/// performs deterministic controlled-bloat coalescing and bounded minimum-waste
/// compression (`<= config.max_rects()`), and clears all per-frame state.
pub fn DamageTracker::flush(
  self : DamageTracker,
  viewport? : @math.Rect,
) -> Array[@math.Rect] {
  let raw = self.pending
  let was_full = self.full_viewport
  self.pending = []
  self.full_viewport = false

  match viewport {
    Some(vp) => {
      if vp.is_empty() {
        return []
      }
      if was_full {
        return [vp]
      }
    }
    None => ()
  }

  let candidates : Array[@math.Rect] = []
  match viewport {
    Some(vp) =>
      for i = 0; i < raw.length(); i = i + 1 {
        let r = raw[i]
        if !r.is_empty() {
          let clipped = r.intersection(vp)
          if !clipped.is_empty() {
            candidates.push(clipped)
          }
        }
      }
    None =>
      for i = 0; i < raw.length(); i = i + 1 {
        let r = raw[i]
        if !r.is_empty() {
          candidates.push(r)
        }
      }
  }

  if candidates.is_empty() {
    return []
  }
  if candidates.length() == 1 {
    return candidates
  }

  candidates.sort_by(compare_rect)

  let merged : Array[@math.Rect] = []
  let work_cap = compute_work_cap(self.config.max_rects)
  let mut prev = @math.Rect::empty()
  for i = 0; i < candidates.length(); i = i + 1 {
    let r = candidates[i]
    if r == prev {
      continue
    }
    prev = r
    insert_and_coalesce(merged, r, self.config)
    if merged.length() > work_cap {
      let _ = compress_one_pair(merged, self.config)
    }
  }

  while merged.length() > self.config.max_rects {
    if !compress_one_pair(merged, self.config) {
      break
    }
  }

  merged.sort_by(compare_rect)
  merged
}
