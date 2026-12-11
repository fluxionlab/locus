///|
/// One ancestor or target step along a hit-test path from `SceneGraph::root()`
/// down to the hit target, pairing the visited `SceneNodeId` with the query
/// point transformed into that node's `W_self` local coordinate space.
#derive(Eq, Debug)
pub struct HitTestEntry {
  priv node : @math.SceneNodeId
  priv local_pos : @math.Vec2
}

///|
/// Scene node identifier for this path entry.
pub fn HitTestEntry::node(self : HitTestEntry) -> @math.SceneNodeId {
  self.node
}

///|
/// Query point expressed in `self.node()`'s `W_self` local coordinate space.
pub fn HitTestEntry::local_pos(self : HitTestEntry) -> @math.Vec2 {
  self.local_pos
}

///|
/// Exact geometric pointer hit-test match containing the hit target, its
/// `W_self` local point, the original finite world point, and the complete
/// root-to-target ancestor entry chain.
#derive(Eq, Debug)
pub struct HitTestResult {
  priv target : @math.SceneNodeId
  priv local_pos : @math.Vec2
  priv world_pos : @math.Vec2
  priv path : Array[HitTestEntry]
}

///|
/// Hit target scene node identifier.
pub fn HitTestResult::target(self : HitTestResult) -> @math.SceneNodeId {
  self.target
}

///|
/// Query point in `self.target()`'s `W_self` local coordinate space.
pub fn HitTestResult::local_pos(self : HitTestResult) -> @math.Vec2 {
  self.local_pos
}

///|
/// Finite world-space query point that produced this hit.
pub fn HitTestResult::world_pos(self : HitTestResult) -> @math.Vec2 {
  self.world_pos
}

///|
/// Defensive copy of the root-to-target `HitTestEntry` chain (matching
/// `SceneGraph::path_from_root(target)` ordering).
pub fn HitTestResult::path(self : HitTestResult) -> Array[HitTestEntry] {
  self.path.copy()
}

///|
/// Root-to-target `SceneNodeId` path extracted from `self.path()`.
pub fn HitTestResult::node_path(
  self : HitTestResult,
) -> Array[@math.SceneNodeId] {
  let len = self.path.length()
  let out : Array[@math.SceneNodeId] = Array(capacity=len)
  for i = 0; i < len; i = i + 1 {
    out.push(self.path[i].node)
  }
  out
}

///|
/// Number of entries in the root-to-target path (`>= 1`).
pub fn HitTestResult::depth(self : HitTestResult) -> Int32 {
  self.path.length()
}

///|
fn sanitize_tolerance(tolerance : Double?) -> Double? {
  match tolerance {
    Some(t) => if t.is_finite() && t > 0.0 { Some(t) } else { None }
    None => None
  }
}

///|
/// Configuration controlling curve flattening tolerance and optional spatial
/// index broad-phase pruning for `hit_test*` queries.
///
/// Any non-finite or non-positive `tolerance` is canonicalized to `None` so
/// `HitTestOptions` never stores `NaN`, `±Infinity`, or `-0.0`.
#derive(Eq, Debug)
pub struct HitTestOptions {
  priv tolerance : Double?
  priv use_spatial_index : Bool
}

///|
/// Default hit-test options: library default curve flattening tolerance and
/// full-tree exact traversal (`use_spatial_index = false`), ensuring inkless
/// transparent hit targets (`opacity == 0.0` or `fill = Paint::None`) are
/// tested accurately.
pub fn HitTestOptions::default() -> HitTestOptions {
  { tolerance: None, use_spatial_index: false }
}

///|
/// Hit-test options enabling broad-phase spatial index pruning on clean frames
/// (automatically falling back to exact full-tree traversal on dirty frames).
pub fn HitTestOptions::spatial_pruned() -> HitTestOptions {
  { tolerance: None, use_spatial_index: true }
}

///|
/// Constructs a `HitTestOptions` value with sanitized tolerance.
pub fn HitTestOptions::new(
  tolerance~ : Double? = None,
  use_spatial_index~ : Bool = false,
) -> HitTestOptions {
  { tolerance: sanitize_tolerance(tolerance), use_spatial_index }
}

///|
/// Optional positive finite curve flattening tolerance (`None` uses the
/// primitive layer default).
pub fn HitTestOptions::tolerance(self : HitTestOptions) -> Double? {
  self.tolerance
}

///|
/// Whether broad-phase `SceneGraph::query_point` pruning is enabled on clean
/// frames.
pub fn HitTestOptions::use_spatial_index(self : HitTestOptions) -> Bool {
  self.use_spatial_index
}

///|
/// Returns a copy with sanitized `tolerance`.
pub fn HitTestOptions::with_tolerance(
  self : HitTestOptions,
  tolerance : Double?,
) -> HitTestOptions {
  { ..self, tolerance: sanitize_tolerance(tolerance) }
}

///|
/// Returns a copy with updated `use_spatial_index`.
pub fn HitTestOptions::with_spatial_index(
  self : HitTestOptions,
  use_spatial_index : Bool,
) -> HitTestOptions {
  { ..self, use_spatial_index }
}

///|
/// Builds a compact parent -> candidate-children adjacency table from
/// `SceneGraph::query_point(world_pos)` so pruned traversal visits only
/// ancestor chains leading to spatial candidates without calling
/// `children_in_paint_order` on all `N` siblings.
///
/// Returns `None` when no attached spatial candidate exists at `world_pos`.
fn build_pruned_adjacency(
  scene : @scene.SceneGraph,
  world_pos : @math.Vec2,
) -> Map[@math.SceneNodeId, Array[@math.SceneNodeId]]? {
  let candidates = scene.query_point(world_pos)
  if candidates.is_empty() {
    return None
  }
  let root = scene.root()
  let allowed_children : Map[@math.SceneNodeId, Array[@math.SceneNodeId]] = Map(
    [],
  )
  let seen : Map[@math.SceneNodeId, Bool] = Map([])
  let mut any_attached = false
  for i = 0; i < candidates.length(); i = i + 1 {
    let cid = candidates[i]
    let chain = scene.path_from_root(cid)
    if chain.is_empty() || chain[0] != root {
      continue
    }
    any_attached = true
    let mut k = chain.length() - 1
    while k >= 1 {
      let child = chain[k]
      if seen.contains(child) {
        break
      }
      seen.set(child, true)
      let parent = chain[k - 1]
      match allowed_children.get(parent) {
        Some(bucket) => bucket.push(child)
        None => allowed_children.set(parent, [child])
      }
      k = k - 1
    }
  }
  if any_attached {
    Some(allowed_children)
  } else {
    None
  }
}

///|
/// Orders a small candidate child subset `kids` of `parent` into exact reverse
/// paint order (`z_index` descending; ties broken by reverse child-list order).
///
/// - `m <= 1`: `O(1)` without touching `scene.children(parent)`.
/// - `m > 1` with distinct `z_index`: `O(m log m)` without touching
///   `scene.children(parent)`.
/// - `m > 1` with at least one `z_index` tie: reads `scene.children(parent)`
///   once to resolve tie order deterministically.
fn order_pruned_children_reverse(
  scene : @scene.SceneGraph,
  parent : @math.SceneNodeId,
  kids : Array[@math.SceneNodeId],
) -> Array[@math.SceneNodeId] {
  let m = kids.length()
  if m <= 1 {
    return kids
  }
  let by_z : Array[(Int32, @math.SceneNodeId)] = Array(capacity=m)
  for i = 0; i < m; i = i + 1 {
    let cid = kids[i]
    let z = scene.z_index(cid).unwrap_or(0)
    by_z.push((z, cid))
  }
  by_z.sort_by((a, b) => {
    if a.0 > b.0 {
      -1
    } else if a.0 < b.0 {
      1
    } else {
      0
    }
  })
  let mut has_tie = false
  for i = 1; i < m; i = i + 1 {
    if by_z[i].0 == by_z[i - 1].0 {
      has_tie = true
      break
    }
  }
  if !has_tie {
    let out : Array[@math.SceneNodeId] = Array(capacity=m)
    for i = 0; i < m; i = i + 1 {
      out.push(by_z[i].1)
    }
    return out
  }
  let kid_pos : Map[@math.SceneNodeId, Int32] = Map([])
  for i = 0; i < m; i = i + 1 {
    kid_pos.set(kids[i], -1)
  }
  let all_children = scene.children(parent)
  let mut found = 0
  for idx = 0; idx < all_children.length(); idx = idx + 1 {
    let cid = all_children[idx]
    if kid_pos.contains(cid) {
      kid_pos.set(cid, idx)
      found = found + 1
      if found == m {
        break
      }
    }
  }
  let entries : Array[(Int32, Int32, @math.SceneNodeId)] = Array(capacity=m)
  for i = 0; i < m; i = i + 1 {
    let (z, cid) = by_z[i]
    let pos = kid_pos.get(cid).unwrap_or(-1)
    entries.push((z, pos, cid))
  }
  entries.sort_by((a, b) => {
    if a.0 > b.0 {
      -1
    } else if a.0 < b.0 {
      1
    } else if a.1 > b.1 {
      -1
    } else if a.1 < b.1 {
      1
    } else {
      0
    }
  })
  let out : Array[@math.SceneNodeId] = Array(capacity=m)
  for i = 0; i < m; i = i + 1 {
    out.push(entries[i].2)
  }
  out
}

///|
/// Narrow-phase self hit-test against `node`'s visual geometry in `W_self`
/// local space.
fn test_self_narrow_phase(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  vis : @primitive.NodeVisual,
  local_pos : @math.Vec2,
  tolerance : Double?,
) -> Bool {
  match vis.kind() {
    Container => false
    Box(bv) => {
      let sz = scene.size(node).unwrap_or(@math.Size::zero())
      bv.contains_local_point(sz, local_pos)
    }
    Path(pv) => pv.contains_local_point(local_pos, tolerance?=tolerance)
    TextRun(tv) => {
      if !tv.is_visible() {
        return false
      }
      let sz = scene.size(node).unwrap_or(@math.Size::zero())
      @math.Rect::from_origin_size(@math.Vec2::zero(), sz).contains_point(
        local_pos,
      )
    }
    Image(iv) => {
      let sz = scene.size(node).unwrap_or(@math.Size::zero())
      iv.contains_local_point(sz, local_pos)
    }
  }
}

///|
/// Recursive depth-first hit-test traversal enforcing:
/// 1. `visible == true` gating,
/// 2. `PointerEvents` subtree short-circuiting,
/// 3. Singularity-safe `W_self` inverse transform via
///    `SceneGraph::world_to_local_point`,
/// 4. Descendant `ClipShape` gating in `W_self` local space prior to reverse
///    paint-order child descent,
/// 5. Narrow-phase self contour testing.
fn hit_test_walk(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  world_pos : @math.Vec2,
  tolerance : Double?,
  pruned_adj : Map[@math.SceneNodeId, Array[@math.SceneNodeId]]?,
  collect_all : Bool,
  path_stack : Array[HitTestEntry],
  results : Array[HitTestResult],
  visited : Ref[Int32],
) -> Unit {
  visited.val = visited.val + 1
  if !scene.visible(node).unwrap_or(false) {
    return
  }
  let vis = match scene.visual(node) {
    None => return
    Some(v) => v
  }
  let pe = vis.pointer_events()
  if !pe.tests_self() && !pe.tests_children() {
    return
  }
  let local_pos = match scene.world_to_local_point(node, world_pos) {
    None => return
    Some(pt) => if pt.is_finite() { pt } else { return }
  }
  path_stack.push({ node, local_pos })

  // Clip gate in node's W_self local space applies to descendants only.
  if pe.tests_children() &&
    vis.clip().contains_local_point(local_pos, tolerance?=tolerance) {
    match pruned_adj {
      None => {
        let ordered = scene.children_in_paint_order(node)
        let mut i = ordered.length() - 1
        while i >= 0 {
          hit_test_walk(
            scene,
            ordered[i],
            world_pos,
            tolerance,
            pruned_adj,
            collect_all,
            path_stack,
            results,
            visited,
          )
          if !collect_all && !results.is_empty() {
            ignore(path_stack.pop())
            return
          }
          i = i - 1
        }
      }
      Some(adj) =>
        match adj.get(node) {
          None => ()
          Some(raw_kids) => {
            let ordered_rev = order_pruned_children_reverse(
              scene, node, raw_kids,
            )
            for i = 0; i < ordered_rev.length(); i = i + 1 {
              hit_test_walk(
                scene,
                ordered_rev[i],
                world_pos,
                tolerance,
                pruned_adj,
                collect_all,
                path_stack,
                results,
                visited,
              )
              if !collect_all && !results.is_empty() {
                ignore(path_stack.pop())
                return
              }
            }
          }
        }
    }
  }

  if pe.tests_self() &&
    test_self_narrow_phase(scene, node, vis, local_pos, tolerance) {
    results.push({ target: node, local_pos, world_pos, path: path_stack.copy() })
  }
  ignore(path_stack.pop())
}

///|
fn hit_test_exec(
  scene : @scene.SceneGraph,
  world_pos : @math.Vec2,
  options : HitTestOptions,
  collect_all : Bool,
) -> (Array[HitTestResult], Int32) {
  let pruned_adj = if options.use_spatial_index && !scene.is_dirty() {
    match build_pruned_adjacency(scene, world_pos) {
      None => return ([], 0)
      Some(adj) => Some(adj)
    }
  } else {
    None
  }
  let path_stack : Array[HitTestEntry] = []
  let results : Array[HitTestResult] = []
  let visited = Ref(0)
  hit_test_walk(
    scene,
    scene.root(),
    world_pos,
    options.tolerance,
    pruned_adj,
    collect_all,
    path_stack,
    results,
    visited,
  )
  (results, visited.val)
}

///|
/// Performs exact geometric pointer hit-testing at finite world coordinates
/// `world_pos`, returning the frontmost hit result in reverse paint order.
pub fn hit_test(
  scene : @scene.SceneGraph,
  world_pos : @math.Vec2,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> HitTestResult? {
  let (results, _) = hit_test_exec(scene, world_pos, options, false)
  if results.is_empty() {
    None
  } else {
    Some(results[0])
  }
}

///|
/// Performs exact geometric pointer hit-testing at raw world coordinates
/// `(x, y)`. Rejects `NaN` or `±Infinity` coordinates immediately by returning
/// `None` without falling back to `(0.0, 0.0)`.
pub fn hit_test_xy(
  scene : @scene.SceneGraph,
  x : Double,
  y : Double,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> HitTestResult? {
  match @math.Vec2::try_new(x, y) {
    None => None
    Some(world_pos) => hit_test(scene, world_pos, options~)
  }
}

///|
/// Performs exact geometric pointer hit-testing at `world_pos` and also
/// returns the count of scene nodes entered during traversal.
pub fn hit_test_with_stats(
  scene : @scene.SceneGraph,
  world_pos : @math.Vec2,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> (HitTestResult?, Int32) {
  let (results, visited) = hit_test_exec(scene, world_pos, options, false)
  let hit = if results.is_empty() { None } else { Some(results[0]) }
  (hit, visited)
}

///|
/// Performs exact geometric pointer hit-testing at raw world coordinates
/// `(x, y)` and returns `(hit, visited_nodes)`. Rejects non-finite coordinates
/// immediately with `(None, 0)`.
pub fn hit_test_xy_with_stats(
  scene : @scene.SceneGraph,
  x : Double,
  y : Double,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> (HitTestResult?, Int32) {
  match @math.Vec2::try_new(x, y) {
    None => (None, 0)
    Some(world_pos) => hit_test_with_stats(scene, world_pos, options~)
  }
}

///|
/// Performs exact geometric pointer hit-testing at `world_pos`, collecting all
/// matching targets in front-to-back reverse paint order.
pub fn hit_test_all(
  scene : @scene.SceneGraph,
  world_pos : @math.Vec2,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> Array[HitTestResult] {
  let (results, _) = hit_test_exec(scene, world_pos, options, true)
  results
}

///|
/// Performs exact geometric pointer hit-testing at raw world coordinates
/// `(x, y)`, collecting all matching targets in front-to-back reverse paint
/// order. Rejects non-finite coordinates immediately with `[]`.
pub fn hit_test_xy_all(
  scene : @scene.SceneGraph,
  x : Double,
  y : Double,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> Array[HitTestResult] {
  match @math.Vec2::try_new(x, y) {
    None => []
    Some(world_pos) => hit_test_all(scene, world_pos, options~)
  }
}
