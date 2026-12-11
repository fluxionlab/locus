///|
const NULL_NODE : Int32 = -1

///|
fn max_i32(a : Int32, b : Int32) -> Int32 {
  if a >= b {
    a
  } else {
    b
  }
}

///|
priv struct BvhNode {
  mut aabb : @math.Rect
  mut parent : Int32
  mut left : Int32
  mut right : Int32
  mut height : Int32
  mut node_id : @math.SceneNodeId
}

///|
/// Acyclic, slot-array backed dynamic AABB tree (BVH) using perimeter SAH
/// descent and AVL height-balancing rotations.
///
/// All tree links are stored as `Int32` indices into the flat `nodes` array
/// (with `NULL_NODE = -1`), avoiding any cyclic object references under
/// Perceus. Active handles are indexed in `id_to_leaf` by generational
/// `SceneNodeId` for ABA-safe O(1) lookup and short-circuiting.
pub struct SpatialIndex {
  priv nodes : Array[BvhNode]
  priv free_list : Array[Int32]
  priv id_to_leaf : Map[@math.SceneNodeId, Int32]
  priv mut root : Int32
  priv mut active : Int32
  priv mut last_query_visited : Int32
  priv mut last_update_visited : Int32
}

///|
/// Creates an empty `SpatialIndex`.
pub fn SpatialIndex::new() -> SpatialIndex {
  {
    nodes: [],
    free_list: [],
    id_to_leaf: Map([]),
    root: NULL_NODE,
    active: 0,
    last_query_visited: 0,
    last_update_visited: 0,
  }
}

///|
fn SpatialIndex::allocate_node(self : SpatialIndex) -> Int32 {
  match self.free_list.pop() {
    Some(idx) => {
      let node = self.nodes[idx]
      node.aabb = @math.Rect::empty()
      node.parent = NULL_NODE
      node.left = NULL_NODE
      node.right = NULL_NODE
      node.height = 0
      node.node_id = @math.SceneNodeId::none()
      idx
    }
    None => {
      let idx = self.nodes.length()
      self.nodes.push({
        aabb: @math.Rect::empty(),
        parent: NULL_NODE,
        left: NULL_NODE,
        right: NULL_NODE,
        height: 0,
        node_id: @math.SceneNodeId::none(),
      })
      idx
    }
  }
}

///|
fn SpatialIndex::free_node(self : SpatialIndex, idx : Int32) -> Unit {
  let node = self.nodes[idx]
  node.aabb = @math.Rect::empty()
  node.parent = NULL_NODE
  node.left = NULL_NODE
  node.right = NULL_NODE
  node.height = -1
  node.node_id = @math.SceneNodeId::none()
  self.free_list.push(idx)
}

///|
/// Performs a local AVL height-balancing rotation around node `i_a` if the
/// height difference between its children exceeds `1`. Returns the new root
/// slot index of this rotated subtree.
fn SpatialIndex::balance(self : SpatialIndex, i_a : Int32) -> Int32 {
  let a = self.nodes[i_a]
  if a.left == NULL_NODE || a.height < 2 {
    return i_a
  }
  let i_b = a.left
  let i_c = a.right
  let b = self.nodes[i_b]
  let c = self.nodes[i_c]
  let balance = c.height - b.height

  // Rotate C up
  if balance > 1 {
    let i_f = c.left
    let i_g = c.right
    let f = self.nodes[i_f]
    let g = self.nodes[i_g]

    let old_parent = a.parent
    c.left = i_a
    c.parent = old_parent
    a.parent = i_c

    if old_parent != NULL_NODE {
      if self.nodes[old_parent].left == i_a {
        self.nodes[old_parent].left = i_c
      } else {
        self.nodes[old_parent].right = i_c
      }
    } else {
      self.root = i_c
    }

    if f.height > g.height {
      c.right = i_f
      f.parent = i_c
      a.right = i_g
      g.parent = i_a
      a.aabb = b.aabb.union(g.aabb)
      c.aabb = a.aabb.union(f.aabb)
      a.height = 1 + max_i32(b.height, g.height)
      c.height = 1 + max_i32(a.height, f.height)
    } else {
      c.right = i_g
      g.parent = i_c
      a.right = i_f
      f.parent = i_a
      a.aabb = b.aabb.union(f.aabb)
      c.aabb = a.aabb.union(g.aabb)
      a.height = 1 + max_i32(b.height, f.height)
      c.height = 1 + max_i32(a.height, g.height)
    }
    return i_c
  }

  // Rotate B up
  if balance < -1 {
    let i_d = b.left
    let i_e = b.right
    let d = self.nodes[i_d]
    let e = self.nodes[i_e]

    let old_parent = a.parent
    b.left = i_a
    b.parent = old_parent
    a.parent = i_b

    if old_parent != NULL_NODE {
      if self.nodes[old_parent].left == i_a {
        self.nodes[old_parent].left = i_b
      } else {
        self.nodes[old_parent].right = i_b
      }
    } else {
      self.root = i_b
    }

    if d.height > e.height {
      b.right = i_d
      d.parent = i_b
      a.left = i_e
      e.parent = i_a
      a.aabb = e.aabb.union(c.aabb)
      b.aabb = a.aabb.union(d.aabb)
      a.height = 1 + max_i32(c.height, e.height)
      b.height = 1 + max_i32(a.height, d.height)
    } else {
      b.right = i_e
      e.parent = i_b
      a.left = i_d
      d.parent = i_a
      a.aabb = d.aabb.union(c.aabb)
      b.aabb = a.aabb.union(e.aabb)
      a.height = 1 + max_i32(c.height, d.height)
      b.height = 1 + max_i32(a.height, e.height)
    }
    return i_b
  }

  i_a
}

///|
fn SpatialIndex::fix_upwards(self : SpatialIndex, start : Int32) -> Int32 {
  let mut index = start
  let mut visited : Int32 = 0
  while index != NULL_NODE {
    visited = visited + 1
    let left = self.nodes[index].left
    let right = self.nodes[index].right
    self.nodes[index].height = 1 +
      max_i32(self.nodes[left].height, self.nodes[right].height)
    self.nodes[index].aabb = self.nodes[left].aabb.union(self.nodes[right].aabb)
    index = self.balance(index)
    index = self.nodes[index].parent
  }
  visited
}

///|
fn SpatialIndex::insert_leaf(self : SpatialIndex, leaf : Int32) -> Int32 {
  if self.root == NULL_NODE {
    self.root = leaf
    self.nodes[leaf].parent = NULL_NODE
    return 1
  }
  let leaf_aabb = self.nodes[leaf].aabb
  let mut index = self.root
  let mut visited : Int32 = 1

  while self.nodes[index].left != NULL_NODE {
    let node = self.nodes[index]
    let left = node.left
    let right = node.right
    let area = node.aabb.perimeter()

    let combined_aabb = node.aabb.union(leaf_aabb)
    let combined_area = combined_aabb.perimeter()

    // Cost of creating a new parent for this node and the new leaf
    let cost = 2.0 * combined_area
    // Minimum cost of pushing the leaf further down the tree
    let inheritance_cost = 2.0 * (combined_area - area)

    // Cost of descending into left child
    let left_node = self.nodes[left]
    let left_combined = leaf_aabb.union(left_node.aabb)
    let cost_left = if left_node.left == NULL_NODE {
      left_combined.perimeter() + inheritance_cost
    } else {
      left_combined.perimeter() - left_node.aabb.perimeter() + inheritance_cost
    }

    // Cost of descending into right child
    let right_node = self.nodes[right]
    let right_combined = leaf_aabb.union(right_node.aabb)
    let cost_right = if right_node.left == NULL_NODE {
      right_combined.perimeter() + inheritance_cost
    } else {
      right_combined.perimeter() -
      right_node.aabb.perimeter() +
      inheritance_cost
    }

    // Stop descending if pairing directly with the current node is cheaper
    if cost < cost_left && cost < cost_right {
      break
    }

    // Descend toward lower SAH cost; tie-break by shallower height for balance
    if cost_left < cost_right {
      index = left
    } else if cost_right < cost_left {
      index = right
    } else if left_node.height <= right_node.height {
      index = left
    } else {
      index = right
    }
    visited = visited + 1
  }

  let sibling = index
  let old_parent = self.nodes[sibling].parent
  let new_parent = self.allocate_node()
  let new_parent_node = self.nodes[new_parent]
  new_parent_node.parent = old_parent
  new_parent_node.aabb = leaf_aabb.union(self.nodes[sibling].aabb)
  new_parent_node.height = self.nodes[sibling].height + 1
  new_parent_node.left = sibling
  new_parent_node.right = leaf
  new_parent_node.node_id = @math.SceneNodeId::none()

  self.nodes[sibling].parent = new_parent
  self.nodes[leaf].parent = new_parent

  if old_parent != NULL_NODE {
    if self.nodes[old_parent].left == sibling {
      self.nodes[old_parent].left = new_parent
    } else {
      self.nodes[old_parent].right = new_parent
    }
  } else {
    self.root = new_parent
  }

  visited + self.fix_upwards(self.nodes[leaf].parent)
}

///|
fn SpatialIndex::remove_leaf(self : SpatialIndex, leaf : Int32) -> Int32 {
  if leaf == self.root {
    self.root = NULL_NODE
    return 1
  }
  let parent = self.nodes[leaf].parent
  let grand_parent = self.nodes[parent].parent
  let sibling = if self.nodes[parent].left == leaf {
    self.nodes[parent].right
  } else {
    self.nodes[parent].left
  }

  if grand_parent != NULL_NODE {
    if self.nodes[grand_parent].left == parent {
      self.nodes[grand_parent].left = sibling
    } else {
      self.nodes[grand_parent].right = sibling
    }
    self.nodes[sibling].parent = grand_parent
    self.free_node(parent)
    1 + self.fix_upwards(grand_parent)
  } else {
    self.root = sibling
    self.nodes[sibling].parent = NULL_NODE
    self.free_node(parent)
    1
  }
}

///|
/// Inserts or updates `id` with `world_aabb`.
///
/// - Invalid handles (`!id.is_valid()`) are safely ignored and return `false`
///   with zero visited tree nodes.
/// - Empty rectangles (`world_aabb.is_empty()`) remove any existing entry for
///   `id` (returning `true`) or are ignored (returning `false`), never
///   inserting empty bounds into the tree.
/// - If `id` is already indexed with an identical `world_aabb`, short-circuits
///   in O(1) without touching the tree, returning `false` with zero visited
///   nodes.
/// - Otherwise inserts or updates the leaf and returns `true`.
pub fn SpatialIndex::upsert(
  self : SpatialIndex,
  id : @math.SceneNodeId,
  world_aabb : @math.Rect,
) -> Bool {
  if !id.is_valid() {
    self.last_update_visited = 0
    return false
  }
  if world_aabb.is_empty() {
    return self.remove(id)
  }
  match self.id_to_leaf.get(id) {
    Some(leaf) => {
      if self.nodes[leaf].aabb == world_aabb {
        self.last_update_visited = 0
        return false
      }
      if leaf == self.root {
        self.nodes[leaf].aabb = world_aabb
        self.last_update_visited = 1
        return true
      }
      let remove_visited = self.remove_leaf(leaf)
      let leaf_node = self.nodes[leaf]
      leaf_node.aabb = world_aabb
      leaf_node.parent = NULL_NODE
      leaf_node.left = NULL_NODE
      leaf_node.right = NULL_NODE
      leaf_node.height = 0
      let insert_visited = self.insert_leaf(leaf)
      self.last_update_visited = remove_visited + insert_visited
      true
    }
    None => {
      let leaf = self.allocate_node()
      let leaf_node = self.nodes[leaf]
      leaf_node.aabb = world_aabb
      leaf_node.node_id = id
      leaf_node.height = 0
      self.id_to_leaf[id] = leaf
      self.active = self.active + 1
      self.last_update_visited = self.insert_leaf(leaf)
      true
    }
  }
}

///|
/// Removes `id` from the index. Returns `true` if `id` was present and removed,
/// or `false` if `id` is invalid or absent.
pub fn SpatialIndex::remove(
  self : SpatialIndex,
  id : @math.SceneNodeId,
) -> Bool {
  if !id.is_valid() {
    self.last_update_visited = 0
    return false
  }
  match self.id_to_leaf.get(id) {
    Some(leaf) => {
      let visited = self.remove_leaf(leaf)
      self.id_to_leaf.remove(id)
      self.free_node(leaf)
      self.active = self.active - 1
      self.last_update_visited = visited
      true
    }
    None => {
      self.last_update_visited = 0
      false
    }
  }
}

///|
/// Returns the stored world AABB for `id`, or `None` if `id` is invalid or not
/// currently indexed.
pub fn SpatialIndex::get_aabb(
  self : SpatialIndex,
  id : @math.SceneNodeId,
) -> @math.Rect? {
  if !id.is_valid() {
    return None
  }
  match self.id_to_leaf.get(id) {
    Some(leaf) => Some(self.nodes[leaf].aabb)
    None => None
  }
}

///|
/// Returns `true` if `id` is currently indexed.
pub fn SpatialIndex::contains(
  self : SpatialIndex,
  id : @math.SceneNodeId,
) -> Bool {
  if !id.is_valid() {
    return false
  }
  self.id_to_leaf.contains(id)
}

///|
/// Returns the number of active leaves currently stored in the index.
pub fn SpatialIndex::active_count(self : SpatialIndex) -> Int32 {
  self.active
}

///|
/// Returns `true` when the index contains no active leaves.
pub fn SpatialIndex::is_empty(self : SpatialIndex) -> Bool {
  self.active == 0
}

///|
/// Removes all entries and releases all backing node slots and diagnostics.
pub fn SpatialIndex::clear(self : SpatialIndex) -> Unit {
  self.nodes.clear()
  self.free_list.clear()
  self.id_to_leaf.clear()
  self.root = NULL_NODE
  self.active = 0
  self.last_query_visited = 0
  self.last_update_visited = 0
}

///|
/// Returns the bounding rectangle of the entire tree, or `Rect::empty()` when
/// the index is empty.
pub fn SpatialIndex::root_bounds(self : SpatialIndex) -> @math.Rect {
  if self.root == NULL_NODE {
    @math.Rect::empty()
  } else {
    self.nodes[self.root].aabb
  }
}

///|
/// Visits every indexed `SceneNodeId` whose world AABB contains `pt` under
/// half-open semantics (`Rect::contains_point`).
pub fn SpatialIndex::query_point_each(
  self : SpatialIndex,
  pt : @math.Vec2,
  f : (@math.SceneNodeId) -> Unit,
) -> Unit {
  if self.root == NULL_NODE || !pt.is_finite() {
    self.last_query_visited = 0
    return
  }
  let stack : Array[Int32] = Array(capacity=32)
  stack.push(self.root)
  let mut visited : Int32 = 0
  while stack.pop() is Some(idx) {
    visited = visited + 1
    let node = self.nodes[idx]
    if !node.aabb.contains_point(pt) {
      continue
    }
    if node.left == NULL_NODE {
      f(node.node_id)
    } else {
      stack.push(node.right)
      stack.push(node.left)
    }
  }
  self.last_query_visited = visited
}

///|
/// Collects all indexed `SceneNodeId`s whose world AABB contains `pt` under
/// half-open semantics (`Rect::contains_point`).
pub fn SpatialIndex::query_point(
  self : SpatialIndex,
  pt : @math.Vec2,
) -> Array[@math.SceneNodeId] {
  let out : Array[@math.SceneNodeId] = []
  self.query_point_each(pt, fn(id) { out.push(id) })
  out
}

///|
/// Visits every indexed `SceneNodeId` whose world AABB strictly intersects
/// `region` (`Rect::intersects`). Empty `region` returns in O(1) with zero
/// visited nodes.
pub fn SpatialIndex::query_rect_each(
  self : SpatialIndex,
  region : @math.Rect,
  f : (@math.SceneNodeId) -> Unit,
) -> Unit {
  if self.root == NULL_NODE || region.is_empty() {
    self.last_query_visited = 0
    return
  }
  let stack : Array[Int32] = Array(capacity=32)
  stack.push(self.root)
  let mut visited : Int32 = 0
  while stack.pop() is Some(idx) {
    visited = visited + 1
    let node = self.nodes[idx]
    if !node.aabb.intersects(region) {
      continue
    }
    if node.left == NULL_NODE {
      f(node.node_id)
    } else {
      stack.push(node.right)
      stack.push(node.left)
    }
  }
  self.last_query_visited = visited
}

///|
/// Collects all indexed `SceneNodeId`s whose world AABB strictly intersects
/// `region` (`Rect::intersects`). Empty `region` returns `[]` in O(1) with zero
/// visited nodes.
pub fn SpatialIndex::query_rect(
  self : SpatialIndex,
  region : @math.Rect,
) -> Array[@math.SceneNodeId] {
  let out : Array[@math.SceneNodeId] = []
  self.query_rect_each(region, fn(id) { out.push(id) })
  out
}

///|
/// Number of internal and leaf BVH nodes inspected by the most recent
/// `query_point*` or `query_rect*` call.
pub fn SpatialIndex::last_query_visited_nodes(self : SpatialIndex) -> Int32 {
  self.last_query_visited
}

///|
/// Number of internal and leaf BVH nodes inspected by the most recent `upsert`
/// or `remove` call.
pub fn SpatialIndex::last_update_visited_nodes(self : SpatialIndex) -> Int32 {
  self.last_update_visited
}

///|
/// Current number of levels in the tree (`0` when empty, `1` for a single leaf,
/// generally `nodes[root].height + 1`).
pub fn SpatialIndex::tree_height(self : SpatialIndex) -> Int32 {
  if self.root == NULL_NODE {
    0
  } else {
    self.nodes[self.root].height + 1
  }
}

///|
/// Exhaustively verifies structural, bounding-volume, acyclicity, handle-map,
/// and free-list conservation invariants of the BVH.
pub fn SpatialIndex::validate_invariants(self : SpatialIndex) -> Bool {
  if self.active < 0 || self.active != self.id_to_leaf.length() {
    return false
  }
  let total_slots = self.nodes.length()
  let seen = Array::make(total_slots, false)
  if self.root == NULL_NODE {
    if self.active != 0 || self.free_list.length() != total_slots {
      return false
    }
    for i = 0; i < self.free_list.length(); i = i + 1 {
      let idx = self.free_list[i]
      if idx < 0 || idx >= total_slots || seen[idx] {
        return false
      }
      seen[idx] = true
      let free_node = self.nodes[idx]
      if free_node.height != -1 ||
        !free_node.node_id.is_none() ||
        !free_node.aabb.is_empty() ||
        free_node.parent != NULL_NODE ||
        free_node.left != NULL_NODE ||
        free_node.right != NULL_NODE {
        return false
      }
    }
    return true
  }
  if self.active == 0 || self.root < 0 || self.root >= total_slots {
    return false
  }
  if self.nodes[self.root].parent != NULL_NODE {
    return false
  }

  let stack : Array[Int32] = Array(capacity=64)
  stack.push(self.root)
  let mut reachable : Int32 = 0
  let mut leaf_count : Int32 = 0

  while stack.pop() is Some(idx) {
    if idx < 0 || idx >= total_slots || seen[idx] {
      return false
    }
    seen[idx] = true
    reachable = reachable + 1
    let node = self.nodes[idx]
    if node.aabb.is_empty() || node.height < 0 {
      return false
    }
    if node.left == NULL_NODE && node.right == NULL_NODE {
      if node.height != 0 || !node.node_id.is_valid() {
        return false
      }
      match self.id_to_leaf.get(node.node_id) {
        Some(mapped) => if mapped != idx { return false }
        None => return false
      }
      leaf_count = leaf_count + 1
    } else if node.left != NULL_NODE && node.right != NULL_NODE {
      if node.left < 0 ||
        node.left >= total_slots ||
        node.right < 0 ||
        node.right >= total_slots ||
        node.left == node.right ||
        !node.node_id.is_none() {
        return false
      }
      let left_node = self.nodes[node.left]
      let right_node = self.nodes[node.right]
      if left_node.parent != idx || right_node.parent != idx {
        return false
      }
      if node.height != 1 + max_i32(left_node.height, right_node.height) {
        return false
      }
      if node.aabb != left_node.aabb.union(right_node.aabb) {
        return false
      }
      stack.push(node.right)
      stack.push(node.left)
    } else {
      return false
    }
  }

  if leaf_count != self.active {
    return false
  }
  if reachable + self.free_list.length() != total_slots {
    return false
  }

  for i = 0; i < self.free_list.length(); i = i + 1 {
    let idx = self.free_list[i]
    if idx < 0 || idx >= total_slots || seen[idx] {
      return false
    }
    seen[idx] = true
    let free_node = self.nodes[idx]
    if free_node.height != -1 ||
      !free_node.node_id.is_none() ||
      !free_node.aabb.is_empty() ||
      free_node.parent != NULL_NODE ||
      free_node.left != NULL_NODE ||
      free_node.right != NULL_NODE {
      return false
    }
  }

  true
}
