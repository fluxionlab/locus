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
  mut local_rect : @math.Rect
  mut content_width : Double
  mut content_height : Double
  mut shaped_text_id : Int32
  mut local_transform : @math.Transform2D
  mut visual : @primitive.NodeVisual
}

///|
/// Retained-mode 2D scene graph backed by generational Arena slots and
/// `@delta.OwnerScope` deterministic disposal.
pub struct SceneGraph {
  priv rt : @core.Runtime
  priv slots : Array[SceneSlot]
  priv free_indices : Array[Int32]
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
pub fn SceneGraph::create_node(
  self : SceneGraph,
  rect? : @math.Rect = @math.Rect::zero(),
  visual? : @primitive.NodeVisual = @primitive.NodeVisual::default_box(None),
  scope? : @core.OwnerScope,
) -> @math.SceneNodeId {
  let id = match self.free_indices.pop() {
    Some(idx) => {
      let slot = self.slots[idx.to_int()]
      slot.alive = true
      slot.local_rect = rect
      slot.content_width = rect.width
      slot.content_height = rect.height
      slot.shaped_text_id = 0
      slot.local_transform = @math.Transform2D::identity()
      slot.visual = visual
      @math.SceneNodeId::new(idx, slot.gen)
    }
    None => {
      let idx = self.slots.length()
      self.slots.push({
        gen: 1,
        alive: true,
        local_rect: rect,
        content_width: rect.width,
        content_height: rect.height,
        shaped_text_id: 0,
        local_transform: @math.Transform2D::identity(),
        visual,
      })
      @math.SceneNodeId::new(idx, 1)
    }
  }
  self.active_nodes += 1
  self.created_nodes += 1
  match scope {
    Some(s) => s.on_cleanup(() => self.remove_node(id))
    None => ()
  }
  id
}

///|
pub fn SceneGraph::is_alive(self : SceneGraph, node : @math.SceneNodeId) -> Bool {
  let idx = node.index().to_int()
  if idx < 0 || idx >= self.slots.length() {
    return false
  }
  let slot = self.slots[idx]
  slot.alive && slot.gen == node.gen()
}

///|
/// Zero-conversion L2 seam allowing Desktop / Canvas L3 coordinators to write
/// solved `@layout` `LayoutPatch` geometry and `shaped_text_id` straight into a
/// scene node.
pub fn SceneGraph::apply_layout_frame(
  self : SceneGraph,
  node : @math.SceneNodeId,
  rect : @math.Rect,
  content_width? : Double = rect.width,
  content_height? : Double = rect.height,
  shaped_text_id? : Int32 = 0,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let slot = self.slots[node.index().to_int()]
  slot.local_rect = rect
  slot.content_width = content_width
  slot.content_height = content_height
  slot.shaped_text_id = shaped_text_id
}

///|
pub fn SceneGraph::local_rect(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Rect? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index().to_int()].local_rect)
}

///|
pub fn SceneGraph::content_size(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Vec2? {
  if !self.is_alive(node) {
    return None
  }
  let slot = self.slots[node.index().to_int()]
  Some(@math.Vec2::new(slot.content_width, slot.content_height))
}

///|
pub fn SceneGraph::shaped_text_id(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> Int32? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index().to_int()].shaped_text_id)
}

///|
pub fn SceneGraph::local_transform(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @math.Transform2D? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index().to_int()].local_transform)
}

///|
pub fn SceneGraph::visual(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> @primitive.NodeVisual? {
  if !self.is_alive(node) {
    return None
  }
  Some(self.slots[node.index().to_int()].visual)
}

///|
pub fn SceneGraph::bind_visual_atom(
  self : SceneGraph,
  scope : @core.OwnerScope,
  node : @math.SceneNodeId,
  visual_atom : @core.Atom[@primitive.NodeVisual],
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  self.active_bindings += 1
  scope.with_scope(() => {
    let _eff = @delta.autorun(self.rt, () => {
      let next_visual = visual_atom.get()
      if self.is_alive(node) {
        self.slots[node.index().to_int()].visual = next_visual
      }
    })
  })
  scope.on_cleanup(() => {
    if self.active_bindings > 0 {
      self.active_bindings -= 1
    }
  })
}

///|
pub fn SceneGraph::remove_node(
  self : SceneGraph,
  node : @math.SceneNodeId,
) -> Unit {
  if !self.is_alive(node) {
    return
  }
  let idx = node.index().to_int()
  let slot = self.slots[idx]
  slot.alive = false
  slot.gen += 1
  slot.local_rect = @math.Rect::zero()
  slot.visual = @primitive.NodeVisual::default_box(None)
  self.free_indices.push(node.index())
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
