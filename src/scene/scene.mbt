///|
#derive(Eq, Debug)
pub struct RetainedDiagnostics {
  active_nodes : Int32
  active_bindings : Int32
  created_nodes : Int32
}

///|
pub fn RetainedDiagnostics::is_clean(self : RetainedDiagnostics) -> Bool {
  self.active_nodes == 0 && self.active_bindings == 0
}

///|
priv struct SceneSlot {
  mut gen : Int32
  mut alive : Bool
  mut parent : @math.SceneNodeId
  children : Array[@math.SceneNodeId]
  mut local_rect : @math.Rect
  mut content_width : Double
  mut content_height : Double
  mut first_baseline : Double
  mut shaped_text_id : Int32
  mut transform_origin : @math.Vec2
  mut local_transform : @math.Transform2D
  mut scroll_offset : @math.Vec2
  mut visual : @primitive.NodeVisual
  mut dirty : Bool
  mut rendered_world_aabb : @math.Rect?
  mut visual_effect : @core.EffectHandle?
}

///|
/// Retained-mode 2D scene graph backed by generational Arena slots, preserving
/// last-rendered world AABBs (`rendered_world_aabb`) and unmounted tombstones
/// (`removed_world_aabbs`) so move/resize/unmount operations emit exact
/// `Old AABB` + `New AABB` damage regions without ghost pixels.
pub struct SceneGraph {
  priv rt : @core.Runtime
  priv slots : Array[SceneSlot]
  priv free_indices : Array[Int32]
  priv dirty_nodes : Array[@math.SceneNodeId]
  priv removed_world_aabbs : Array[@math.Rect]
  priv mut active_nodes : Int32
  priv mut active_bindings : Int32
  priv mut created_nodes : Int32
}

///|
pub fn SceneGraph::new(rt : @core.Runtime) -> SceneGraph {
  {
    rt,
    slots: [],
    free_indices: [],
    dirty_nodes: [],
    removed_world_aabbs: [],
    active_nodes: 0,
    active_bindings: 0,
    created_nodes: 0,
  }
}

///|
pub fn SceneGraph::runtime(self : SceneGraph) -> @core.Runtime {
  self.rt
}

///|
fn pack_scene_id(index : Int32, gen : Int32) -> @math.SceneNodeId {
  let g = gen.reinterpret_as_uint().to_uint64()
  let idx = index.reinterpret_as_uint().to_uint64()
  @math.SceneNodeId::from_u64((g << 32) | idx)
}

///|
fn SceneGraph::mark_dirty(self : SceneGraph, node : @math.SceneNodeId) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let slot = self.slots[node.index()]
  if !slot.dirty {
    slot.dirty = true
    self.dirty_nodes.push(node)
  }
  for i = 0; i < slot.children.length(); i = i + 1 {
    self.mark_dirty(slot.children[i])
  }
}

///|
/// Allocates a scene node in the Arena. Automatically attaches cleanup to
/// `rt.current_scope()` when `scope` is omitted, and rejects dead explicit
/// scopes without leaking slots.
pub fn SceneGraph::create_node(
  self : SceneGraph,
  rect? : @math.Rect = @math.Rect::zero(),
  visual? : @primitive.NodeVisual = @primitive.NodeVisual::default_box(None),
  scope? : @core.OwnerScope,
) -> @math.SceneNodeId {
  match scope {
    Some(s) =>
      if !s.is_alive() {
        return @math.SceneNodeId::none()
      }
    None => ()
  }
  let id = match self.free_indices.pop() {
    Some(idx) => {
      let slot = self.slots[idx]
      slot.alive = true
      slot.parent = @math.SceneNodeId::none()
      slot.children.clear()
      slot.local_rect = rect
      slot.content_width = rect.width
      slot.content_height = rect.height
      slot.first_baseline = 0.0
      slot.shaped_text_id = 0
      slot.transform_origin = @math.Vec2::zero()
      slot.local_transform = @math.Transform2D::identity()
      slot.scroll_offset = @math.Vec2::zero()
      slot.visual = visual
      slot.dirty = true
      slot.rendered_world_aabb = None
      slot.visual_effect = None
      pack_scene_id(idx, slot.gen)
    }
    None => {
      let idx = self.slots.length()
      self.slots.push({
        gen: 1,
        alive: true,
        parent: @math.SceneNodeId::none(),
        children: [],
        local_rect: rect,
        content_width: rect.width,
        content_height: rect.height,
        first_baseline: 0.0,
        shaped_text_id: 0,
        transform_origin: @math.Vec2::zero(),
        local_transform: @math.Transform2D::identity(),
        scroll_offset: @math.Vec2::zero(),
        visual,
        dirty: true,
        rendered_world_aabb: None,
        visual_effect: None,
      })
      pack_scene_id(idx, 1)
    }
  }
  self.dirty_nodes.push(id)
  self.active_nodes += 1
  self.created_nodes += 1
  match scope {
    Some(s) => s.on_cleanup(() => self.remove_node(id))
    None =>
      match self.rt.current_scope() {
        Some(sid) =>
          if self.rt.is_scope_alive(sid) {
            self.rt.on_cleanup(() => self.remove_node(id))
          }
        None => ()
      }
  }
  id
}

///|
pub fn SceneGraph::is_alive(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> Bool {
  if !node.is_valid() {
    return false
  }
  let idx = node.index()
  if idx < 0 || idx >= self.slots.length() {
    return false
  }
  let slot = self.slots[idx]
  slot.alive && slot.gen == node.gen()
}

///|
pub fn SceneGraph::append_child(
  self : SceneGraph,
  parent : @math.SceneNodeId,
  child : @math.SceneNodeId,
) -> Unit {
  if !self.is_alive(parent) || !self.is_alive(child) || parent == child {
    return
  }
  let old_parent = self.slots[child.index()].parent
  if self.is_alive(old_parent) {
    let siblings = self.slots[old_parent.index()].children
    for i = 0; i < siblings.length(); i = i + 1 {
      if siblings[i] == child {
        ignore(siblings.remove(i))
        break
      }
    }
  }
  self.slots[child.index()].parent = parent
  self.slots[parent.index()].children.push(child)
  self.mark_dirty(child)
}

///|
pub fn SceneGraph::children(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> Array[@math.SceneNodeId] {
  if !self.is_alive(node) {
    return []
  }
  self.slots[node.index()].children
}

///|
/// Returns the ancestor chain from `node` up to the root (powering Desktop L3
/// keyboard focus & shortcut bubbling).
pub fn SceneGraph::ancestors(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> Array[@math.SceneNodeId] {
  let chain : Array[@math.SceneNodeId] = []
  let mut cur = node
  while self.is_alive(cur) {
    chain.push(cur)
    cur = self.slots[cur.index()].parent
  }
  chain
}

///|
/// Zero-conversion scalar seam accepting solved `@layout` `LayoutFrame` values
/// directly without intermediate nominal `Rect` copying, preserving
/// `rendered_world_aabb` untouched until frame damage flush.
pub fn SceneGraph::apply_layout_scalars(
  self : SceneGraph,
  node : @math.SceneNodeId,
  x : Double,
  y : Double,
  width : Double,
  height : Double,
  content_width? : Double = width,
  content_height? : Double = height,
  first_baseline? : Double = 0.0,
  shaped_text_id? : Int32 = 0,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let next_rect = @math.Rect::new(x, y, width, height)
  let slot = self.slots[node.index()]
  if slot.local_rect != next_rect ||
    slot.content_width != content_width ||
    slot.content_height != content_height ||
    slot.first_baseline != first_baseline ||
    slot.shaped_text_id != shaped_text_id {
    slot.local_rect = next_rect
    slot.content_width = content_width
    slot.content_height = content_height
    slot.first_baseline = first_baseline
    slot.shaped_text_id = shaped_text_id
    self.mark_dirty(node)
  }
}

///|
pub fn SceneGraph::apply_layout_frame(
  self : SceneGraph,
  node : @math.SceneNodeId,
  rect : @math.Rect,
  content_width? : Double = rect.width,
  content_height? : Double = rect.height,
  first_baseline? : Double = 0.0,
  shaped_text_id? : Int32 = 0,
) -> Unit {
  self.apply_layout_scalars(
    node,
    rect.x,
    rect.y,
    rect.width,
    rect.height,
    content_width~,
    content_height~,
    first_baseline~,
    shaped_text_id~,
  )
}

///|
pub fn SceneGraph::set_local_transform(
  self : SceneGraph,
  node : @math.SceneNodeId,
  transform : @math.Transform2D,
  origin? : @math.Vec2,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let slot = self.slots[node.index()]
  let next_origin = origin.unwrap_or(slot.transform_origin)
  if slot.local_transform != transform || slot.transform_origin != next_origin {
    slot.local_transform = transform
    slot.transform_origin = next_origin
    self.mark_dirty(node)
  }
}

///|
pub fn SceneGraph::set_scroll_offset(
  self : SceneGraph,
  node : @math.SceneNodeId,
  scroll : @math.Vec2,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let slot = self.slots[node.index()]
  if slot.scroll_offset != scroll {
    slot.scroll_offset = scroll
    for i = 0; i < slot.children.length(); i = i + 1 {
      self.mark_dirty(slot.children[i])
    }
  }
}

///|
/// Canonical `W_self(N)` matrix:
/// `W_children(parent(N)) * Translate(rect.x + ox, rect.y + oy) * local_transform * Translate(-ox, -oy)`.
pub fn SceneGraph::self_world_transform(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Transform2D {
  if !self.is_alive(node) {
    return @math.Transform2D::identity()
  }
  let slot = self.slots[node.index()]
  let parent_w = if self.is_alive(slot.parent) {
    self.children_world_transform(slot.parent)
  } else {
    @math.Transform2D::identity()
  }
  let ox = slot.transform_origin.x
  let oy = slot.transform_origin.y
  let t_pre = @math.Transform2D::translate(
    slot.local_rect.x + ox,
    slot.local_rect.y + oy,
  )
  let t_post = @math.Transform2D::translate(-ox, -oy)
  parent_w.mul(t_pre).mul(slot.local_transform).mul(t_post)
}

///|
/// Canonical `W_children(N) = W_self(N) * Translate(-scroll.x, -scroll.y)`:
/// only children scroll, leaving `N`'s own background and `ClipShape` stationary.
pub fn SceneGraph::children_world_transform(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Transform2D {
  if !self.is_alive(node) {
    return @math.Transform2D::identity()
  }
  let slot = self.slots[node.index()]
  self
  .self_world_transform(node)
  .mul(@math.Transform2D::translate(-slot.scroll_offset.x, -slot.scroll_offset.y))
}

///|
/// Maps a rectangle in `node`'s local `[0, 0, w, h]` box space (such as a text
/// caret rect from `TextLayoutQuery`) into window/world logical coordinates for
/// OS IME candidate windows and Accessibility bounds.
pub fn SceneGraph::local_to_world_rect(
  self : SceneGraph,
  node : @math.SceneNodeId,
  local_rect : @math.Rect,
) -> @math.Rect {
  self.self_world_transform(node).transform_rect_aabb(local_rect)
}

///|
/// Computes `node`'s clipped, ink-expanded (`Stroke` + `BoxShadow`) world AABB.
pub fn SceneGraph::compute_world_visual_aabb(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Rect {
  if !self.is_alive(node) {
    return @math.Rect::zero()
  }
  let slot = self.slots[node.index()]
  if !slot.visual.visible || !(slot.visual.opacity > 0.0) {
    return @math.Rect::zero()
  }
  let local_box = @math.Rect::new(
    0.0,
    0.0,
    slot.local_rect.width,
    slot.local_rect.height,
  )
  if local_box.is_empty() {
    return @math.Rect::zero()
  }
  let ink_local = local_box.inflate(slot.visual.visual_outset())
  let mut world_aabb = self.self_world_transform(node).transform_rect_aabb(ink_local)
  // Intersect with ancestor `ClipGroup` scissors (evaluated in each ancestor's `W_self`)
  let mut anc = slot.parent
  while self.is_alive(anc) {
    let anc_slot = self.slots[anc.index()]
    if !anc_slot.visual.visible || !(anc_slot.visual.opacity > 0.0) {
      return @math.Rect::zero()
    }
    match anc_slot.visual.kind {
      ClipGroup(..) => {
        let clip_local = @math.Rect::new(
          0.0,
          0.0,
          anc_slot.local_rect.width,
          anc_slot.local_rect.height,
        )
        let clip_world = self
          .self_world_transform(anc)
          .transform_rect_aabb(clip_local)
        world_aabb = world_aabb.intersection(clip_world)
        if world_aabb.is_empty() {
          return @math.Rect::zero()
        }
      }
      _ => ()
    }
    anc = anc_slot.parent
  }
  world_aabb
}

///|
/// Commits dirty nodes and unmounted tombstones for the current frame, invoking
/// `emit_rect` on every damaged old and new world AABB and latching
/// `rendered_world_aabb` for subsequent incremental diffs.
pub fn SceneGraph::flush_frame_damage(
  self : SceneGraph,
  emit_rect : (@math.Rect) -> Unit,
) -> Unit {
  for i = 0; i < self.removed_world_aabbs.length(); i = i + 1 {
    let old_r = self.removed_world_aabbs[i]
    if !old_r.is_empty() {
      emit_rect(old_r)
    }
  }
  self.removed_world_aabbs.clear()
  for i = 0; i < self.dirty_nodes.length(); i = i + 1 {
    let node = self.dirty_nodes[i]
    if self.is_alive(node) {
      let slot = self.slots[node.index()]
      if slot.dirty {
        slot.dirty = false
        let new_aabb = self.compute_world_visual_aabb(node)
        match slot.rendered_world_aabb {
          Some(old_aabb) =>
            if old_aabb != new_aabb {
              if !old_aabb.is_empty() {
                emit_rect(old_aabb)
              }
              if !new_aabb.is_empty() {
                emit_rect(new_aabb)
              }
            } else {
              // Same bounds, visual material changed (e.g. color / text)
              if !new_aabb.is_empty() {
                emit_rect(new_aabb)
              }
            }
          None =>
            if !new_aabb.is_empty() {
              emit_rect(new_aabb)
            }
        }
        slot.rendered_world_aabb = Some(new_aabb)
      }
    }
  }
  self.dirty_nodes.clear()
}

///|
pub fn SceneGraph::local_rect(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Rect? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index()].local_rect)
}

///|
pub fn SceneGraph::content_size(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Vec2? {
  if !self.is_alive(node) {
    return None
  }
  let slot = self.slots[node.index()]
  Some(@math.Vec2::new(slot.content_width, slot.content_height))
}

///|
pub fn SceneGraph::first_baseline(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> Double? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index()].first_baseline)
}

///|
pub fn SceneGraph::shaped_text_id(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> Int32? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index()].shaped_text_id)
}

///|
pub fn SceneGraph::scroll_offset(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Vec2? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index()].scroll_offset)
}

///|
pub fn SceneGraph::visual(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @primitive.NodeVisual? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index()].visual)
}

///|
fn SceneGraph::detach_visual_binding(self : SceneGraph, idx : Int32) -> Unit {
  let slot = self.slots[idx]
  match slot.visual_effect {
    Some(eff) => {
      slot.visual_effect = None
      self.active_bindings -= 1
      eff.dispose()
    }
    None => ()
  }
}

///|
/// Binds a tracked reactive visual getter `() -> NodeVisual` (accepting `@delta`
/// `Atom::get`, `Computed::get`, or derived expressions) to `node`.
pub fn SceneGraph::bind_visual(
  self : SceneGraph,
  node : @math.SceneNodeId,
  read_visual : () -> @primitive.NodeVisual,
  scope? : @core.OwnerScope,
  scheduler? : &@core.Scheduler,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  match scope {
    Some(s) => if !s.is_alive() { return }
    None => ()
  }
  let idx = node.index()
  self.detach_visual_binding(idx)
  let register = () => {
    let eff = @delta.autorun_with_options(self.rt, scheduler?, _ctx => {
      let next_visual = read_visual()
      if self.is_alive(node) {
        let slot = self.slots[idx]
        if slot.visual != next_visual {
          slot.visual = next_visual
          self.mark_dirty(node)
        }
      }
    })
    if self.is_alive(node) && eff.is_alive() {
      self.slots[idx].visual_effect = Some(eff)
      self.active_bindings += 1
      match scope {
        Some(s) =>
          s.on_cleanup(() => {
            if self.is_alive(node) {
              self.detach_visual_binding(idx)
            }
          })
        None =>
          match self.rt.current_scope() {
            Some(sid) =>
              if self.rt.is_scope_alive(sid) {
                self.rt.on_cleanup(() => {
                  if self.is_alive(node) {
                    self.detach_visual_binding(idx)
                  }
                })
              }
            None => ()
          }
      }
    } else {
      eff.dispose()
    }
  }
  self.rt.without_owner(register)
}

///|
pub fn SceneGraph::remove_node(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let idx = node.index()
  let child_snapshot = self.slots[idx].children.copy()
  for i = 0; i < child_snapshot.length(); i = i + 1 {
    self.remove_node(child_snapshot[i])
  }
  self.detach_visual_binding(idx)
  let slot = self.slots[idx]
  if self.is_alive(slot.parent) {
    let siblings = self.slots[slot.parent.index()].children
    for i = 0; i < siblings.length(); i = i + 1 {
      if siblings[i] == node {
        ignore(siblings.remove(i))
        break
      }
    }
  }
  match slot.rendered_world_aabb {
    Some(prev) =>
      if !prev.is_empty() {
        self.removed_world_aabbs.push(prev)
      }
    None => ()
  }
  slot.alive = false
  slot.gen = if slot.gen == 2147483647 { 1 } else { slot.gen + 1 }
  slot.parent = @math.SceneNodeId::none()
  slot.children.clear()
  slot.local_rect = @math.Rect::zero()
  slot.rendered_world_aabb = None
  slot.dirty = false
  slot.visual = @primitive.NodeVisual::default_box(None)
  self.free_indices.push(idx)
  self.active_nodes -= 1
}

///|
pub fn SceneGraph::diagnostics(self : SceneGraph) -> RetainedDiagnostics {
  {
    active_nodes: self.active_nodes,
    active_bindings: self.active_bindings,
    created_nodes: self.created_nodes,
  }
}
