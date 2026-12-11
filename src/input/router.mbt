///|
priv struct ListenerEntry {
  node : @math.SceneNodeId
  kind : PointerEventKind
  callback : (PointerEventContext) -> Unit
  mut scope_id : @delta_core.ScopeId?
}

///|
priv struct PointerState {
  mut last_world_pos : @math.Vec2
  mut has_position : Bool
  mut hover_path : Array[@math.SceneNodeId]
  mut captured_node : @math.SceneNodeId?
  mut captured_last_local_pos : @math.Vec2
  mut last_modifiers : KeyModifiers
}

///|
fn PointerState::new() -> PointerState {
  {
    last_world_pos: @math.Vec2::zero(),
    has_position: false,
    hover_path: [],
    captured_node: None,
    captured_last_local_pos: @math.Vec2::zero(),
    last_modifiers: KeyModifiers::none(),
  }
}

///|
fn remove_int32_from_array(arr : Array[Int32], target : Int32) -> Bool {
  let len = arr.length()
  for i = 0; i < len; i = i + 1 {
    if arr[i] == target {
      ignore(arr.remove(i))
      return true
    }
  }
  false
}

///|
fn node_in_array(
  arr : Array[@math.SceneNodeId],
  target : @math.SceneNodeId,
) -> Bool {
  for i = 0; i < arr.length(); i = i + 1 {
    if arr[i] == target {
      return true
    }
  }
  false
}

///|
fn safe_world_to_local(
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  world_pos : @math.Vec2,
) -> @math.Vec2 {
  match scene.world_to_local_point(node, world_pos) {
    Some(pt) => if pt.is_finite() { pt } else { @math.Vec2::zero() }
    None => @math.Vec2::zero()
  }
}

///|
/// Stateful multi-pointer interaction router providing:
/// - Concurrent per-`pointer_id` state tracking,
/// - Pointer capture with cross-boundary coordinate conversion and automatic
///   unload self-healing (`Cancel` + dead-bucket cleanup + hover recompute),
/// - LCA-based incremental `Leave` (bottom-up, non-bubbling) / `Enter`
///   (top-down, non-bubbling) diffing on pointer movement and stationary
///   `sync_hover(SceneGraph)`,
/// - Cycle-free listener registry attached to `@delta_core.OwnerScope` with
///   idempotent dual-path disposal and reentrant-safe bubbling dispatch.
///
/// `PointerRouter` intentionally holds no strong reference to `SceneGraph` or
/// `OwnerScope` objects, preventing Perceus reference cycles.
pub struct PointerRouter {
  priv rt : @delta_core.Runtime
  priv listeners : Map[Int32, ListenerEntry]
  priv node_listeners : Map[@math.SceneNodeId, Array[Int32]]
  priv pointers : Map[Int32, PointerState]
  priv mut next_listener_id : Int32
  priv mut active_listener_scopes : Int32
}

///|
/// Creates a new `PointerRouter` associated with `@delta_core.Runtime`.
pub fn PointerRouter::new(rt : @delta_core.Runtime) -> PointerRouter {
  {
    rt,
    listeners: Map([]),
    node_listeners: Map([]),
    pointers: Map([]),
    next_listener_id: 1,
    active_listener_scopes: 0,
  }
}

///|
/// Returns the `@delta_core.Runtime` bound to this router.
pub fn PointerRouter::runtime(self : PointerRouter) -> @delta_core.Runtime {
  self.rt
}

///|
/// Returns a snapshot of active listeners, listener child scopes, tracked
/// pointers, and active pointer captures.
pub fn PointerRouter::diagnostics(self : PointerRouter) -> RouterDiagnostics {
  let mut active_captures : Int32 = 0
  self.pointers.each((_, state) => {
    match state.captured_node {
      Some(_) => active_captures = active_captures + 1
      None => ()
    }
  })
  {
    active_listeners: self.listeners.length(),
    active_listener_scopes: self.active_listener_scopes,
    active_pointers: self.pointers.length(),
    active_captures,
  }
}

///|
/// Disposes all registered listeners, their `@delta_core` child scopes, and
/// all tracked pointer/capture state. Idempotent.
pub fn PointerRouter::dispose(self : PointerRouter) -> Unit {
  let scopes_to_dispose : Array[@delta_core.ScopeId] = []
  self.listeners.each((_, entry) => {
    match entry.scope_id {
      Some(sid) => {
        entry.scope_id = None
        scopes_to_dispose.push(sid)
      }
      None => ()
    }
  })
  self.listeners.clear()
  self.node_listeners.clear()
  self.pointers.clear()
  self.active_listener_scopes = 0
  for i = 0; i < scopes_to_dispose.length(); i = i + 1 {
    self.rt.dispose_scope(scopes_to_dispose[i])
  }
}

///|
fn PointerRouter::get_or_create_pointer(
  self : PointerRouter,
  pointer_id : Int32,
) -> PointerState {
  match self.pointers.get(pointer_id) {
    Some(state) => state
    None => {
      let state = PointerState::new()
      self.pointers.set(pointer_id, state)
      state
    }
  }
}

///|
fn PointerRouter::remove_listener_internal(
  self : PointerRouter,
  id : Int32,
  from_scope_cleanup : Bool,
) -> Bool {
  let entry = match self.listeners.get(id) {
    None => return false
    Some(e) => e
  }
  self.listeners.remove(id)
  match self.node_listeners.get(entry.node) {
    Some(bucket) => {
      ignore(remove_int32_from_array(bucket, id))
      if bucket.is_empty() {
        self.node_listeners.remove(entry.node)
      }
    }
    None => ()
  }
  let sid_to_dispose : @delta_core.ScopeId? = match entry.scope_id {
    Some(sid) => {
      entry.scope_id = None
      self.active_listener_scopes = self.active_listener_scopes - 1
      if from_scope_cleanup {
        None
      } else {
        Some(sid)
      }
    }
    None => None
  }
  match sid_to_dispose {
    Some(sid) => self.rt.dispose_scope(sid)
    None => ()
  }
  true
}

///|
/// Registers a listener for `(node, kind)` on this router.
///
/// Scope attachment mirrors `SceneGraph`:
/// - Invalid `node` handles are rejected with `ListenerHandle::none()`.
/// - An explicit disposed `scope` (`!scope.is_alive()`) is rejected with
///   `ListenerHandle::none()` without mutating counts or `@delta` state.
/// - A live explicit `scope`, or ambient `rt.current_scope()` when `scope` is
///   omitted, attaches a lightweight child scope that idempotently unregisters
///   the listener upon disposal.
pub fn PointerRouter::on(
  self : PointerRouter,
  node : @math.SceneNodeId,
  kind : PointerEventKind,
  handler : (PointerEventContext) -> Unit,
  scope? : @delta_core.OwnerScope,
) -> ListenerHandle {
  if !node.is_valid() {
    return ListenerHandle::none()
  }
  let child_scope : @delta_core.OwnerScope? = match scope {
    Some(s) => {
      if !s.is_alive() {
        return ListenerHandle::none()
      }
      Some(self.rt.with_scope(s, () => self.rt.create_scope()))
    }
    None =>
      match self.rt.current_scope() {
        Some(_) => Some(self.rt.create_scope())
        None => None
      }
  }
  let id = self.next_listener_id
  self.next_listener_id = id + 1
  let scope_id = match child_scope {
    Some(cs) => Some(cs.id())
    None => None
  }
  let entry : ListenerEntry = { node, kind, callback: handler, scope_id, }
  self.listeners.set(id, entry)
  match self.node_listeners.get(node) {
    Some(bucket) => bucket.push(id)
    None => self.node_listeners.set(node, [id])
  }
  match child_scope {
    Some(cs) => {
      self.active_listener_scopes = self.active_listener_scopes + 1
      cs.on_cleanup(() => ignore(self.remove_listener_internal(id, true)))
    }
    None => ()
  }
  ListenerHandle::from_id(id)
}

///|
/// Idempotently unregisters a previously registered listener and disposes its
/// child `@delta_core` scope if attached. Returns `true` if a live listener
/// was removed.
pub fn PointerRouter::off(
  self : PointerRouter,
  handle : ListenerHandle,
) -> Bool {
  if !handle.is_valid() {
    return false
  }
  self.remove_listener_internal(handle.id, false)
}

///|
/// Removes all listeners registered on `node` and disposes their child scopes.
/// Returns the number of listeners removed.
pub fn PointerRouter::remove_node_listeners(
  self : PointerRouter,
  node : @math.SceneNodeId,
) -> Int32 {
  if !node.is_valid() {
    return 0
  }
  let ids = match self.node_listeners.get(node) {
    None => return 0
    Some(bucket) => bucket.copy()
  }
  self.node_listeners.remove(node)
  let scopes_to_dispose : Array[@delta_core.ScopeId] = []
  let mut removed : Int32 = 0
  for i = 0; i < ids.length(); i = i + 1 {
    let lid = ids[i]
    match self.listeners.get(lid) {
      None => ()
      Some(entry) => {
        self.listeners.remove(lid)
        removed = removed + 1
        match entry.scope_id {
          Some(sid) => {
            entry.scope_id = None
            self.active_listener_scopes = self.active_listener_scopes - 1
            scopes_to_dispose.push(sid)
          }
          None => ()
        }
      }
    }
  }
  for i = 0; i < scopes_to_dispose.length(); i = i + 1 {
    self.rt.dispose_scope(scopes_to_dispose[i])
  }
  removed
}

///|
/// Removes listener buckets belonging to any node no longer alive in `scene`
/// (`!scene.contains(node)`). Returns total listeners removed.
pub fn PointerRouter::prune_dead_nodes(
  self : PointerRouter,
  scene : @scene.SceneGraph,
) -> Int32 {
  let dead_nodes : Array[@math.SceneNodeId] = []
  self.node_listeners.each((node, _) => {
    if !scene.contains(node) {
      dead_nodes.push(node)
    }
  })
  let mut total : Int32 = 0
  for i = 0; i < dead_nodes.length(); i = i + 1 {
    total = total + self.remove_node_listeners(dead_nodes[i])
  }
  total
}

///|
/// Returns the number of active listeners currently registered on `node`.
pub fn PointerRouter::listener_count(
  self : PointerRouter,
  node : @math.SceneNodeId,
) -> Int32 {
  match self.node_listeners.get(node) {
    None => 0
    Some(bucket) => bucket.length()
  }
}

///|
/// Assigns pointer capture for `pointer_id` to `node_id`.
///
/// Rejects invalid handles (`!node_id.is_valid()`) by returning `false`.
pub fn PointerRouter::set_pointer_capture(
  self : PointerRouter,
  pointer_id : Int32,
  node_id : @math.SceneNodeId,
) -> Bool {
  if !node_id.is_valid() {
    return false
  }
  let state = self.get_or_create_pointer(pointer_id)
  if state.captured_node != Some(node_id) {
    state.captured_last_local_pos = @math.Vec2::zero()
  }
  state.captured_node = Some(node_id)
  true
}

///|
/// Releases any active pointer capture for `pointer_id`. Returns `true` if a
/// capture was active and released.
pub fn PointerRouter::release_pointer_capture(
  self : PointerRouter,
  pointer_id : Int32,
) -> Bool {
  match self.pointers.get(pointer_id) {
    None => false
    Some(state) =>
      match state.captured_node {
        None => false
        Some(_) => {
          state.captured_node = None
          state.captured_last_local_pos = @math.Vec2::zero()
          true
        }
      }
  }
}

///|
/// Returns the currently captured node for `pointer_id`, if any.
pub fn PointerRouter::captured_node(
  self : PointerRouter,
  pointer_id : Int32,
) -> @math.SceneNodeId? {
  match self.pointers.get(pointer_id) {
    None => None
    Some(state) => state.captured_node
  }
}

///|
/// Returns a defensive copy of the current root-to-target hover path for
/// `pointer_id`.
pub fn PointerRouter::hover_path(
  self : PointerRouter,
  pointer_id : Int32,
) -> Array[@math.SceneNodeId] {
  match self.pointers.get(pointer_id) {
    None => []
    Some(state) => state.hover_path.copy()
  }
}

///|
/// Returns the innermost currently hovered node for `pointer_id`, if any.
pub fn PointerRouter::hover_target(
  self : PointerRouter,
  pointer_id : Int32,
) -> @math.SceneNodeId? {
  match self.pointers.get(pointer_id) {
    None => None
    Some(state) => {
      let len = state.hover_path.length()
      if len == 0 {
        None
      } else {
        Some(state.hover_path[len - 1])
      }
    }
  }
}

///|
/// Returns the last known finite world position for `pointer_id`, if tracked
/// inside the viewport.
pub fn PointerRouter::last_world_pos(
  self : PointerRouter,
  pointer_id : Int32,
) -> @math.Vec2? {
  match self.pointers.get(pointer_id) {
    None => None
    Some(state) =>
      if state.has_position {
        Some(state.last_world_pos)
      } else {
        None
      }
  }
}

///|
/// Removes tracked pointer state for `pointer_id` (e.g. after a touch sequence
/// ends). Returns `true` if the pointer entry existed.
pub fn PointerRouter::remove_pointer(
  self : PointerRouter,
  pointer_id : Int32,
) -> Bool {
  if self.pointers.contains(pointer_id) {
    self.pointers.remove(pointer_id)
    true
  } else {
    false
  }
}

///|
fn PointerRouter::is_node_referenced_by_later_pointers(
  self : PointerRouter,
  node : @math.SceneNodeId,
  pointer_ids : Array[Int32],
  start_idx : Int32,
) -> Bool {
  for k = start_idx; k < pointer_ids.length(); k = k + 1 {
    match self.pointers.get(pointer_ids[k]) {
      None => ()
      Some(st) => {
        if st.captured_node == Some(node) {
          return true
        }
        if node_in_array(st.hover_path, node) {
          return true
        }
      }
    }
  }
  false
}

///|
fn PointerRouter::cleanup_or_defer_dead_node(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  node : @math.SceneNodeId,
  later_pointer_ids : Array[Int32],
  later_start_idx : Int32,
  deferred_dead_nodes : Array[@math.SceneNodeId],
) -> Unit {
  if scene.contains(node) {
    return
  }
  if self.is_node_referenced_by_later_pointers(
      node, later_pointer_ids, later_start_idx,
    ) {
    if !node_in_array(deferred_dead_nodes, node) {
      deferred_dead_nodes.push(node)
    }
  } else {
    ignore(self.remove_node_listeners(node))
  }
}

///|
/// Records `event` into `out_events` and invokes all matching listeners on
/// `event.current_target` in registration order using a reentrancy-safe
/// snapshot. Returns `true` if `stop_propagation()` or
/// `stop_immediate_propagation()` was invoked.
fn PointerRouter::invoke_node_listeners(
  self : PointerRouter,
  event : PointerEvent,
  out_events : Array[PointerEvent],
) -> Bool {
  out_events.push(event)
  let snapshot : Array[Int32] = match
    self.node_listeners.get(event.current_target) {
    None => return false
    Some(bucket) => {
      let matched : Array[Int32] = []
      for i = 0; i < bucket.length(); i = i + 1 {
        let lid = bucket[i]
        match self.listeners.get(lid) {
          Some(entry) => if entry.kind == event.kind { matched.push(lid) }
          None => ()
        }
      }
      matched
    }
  }
  if snapshot.is_empty() {
    return false
  }
  let ctx = PointerEventContext::new(event)
  for i = 0; i < snapshot.length(); i = i + 1 {
    let lid = snapshot[i]
    match self.listeners.get(lid) {
      None => ()
      Some(entry) => {
        (entry.callback)(ctx)
        if ctx.is_immediate_propagation_stopped() {
          break
        }
      }
    }
  }
  ctx.is_propagation_stopped()
}

///|
fn PointerRouter::dispatch_non_bubbling(
  self : PointerRouter,
  pointer_id : Int32,
  kind : PointerEventKind,
  target : @math.SceneNodeId,
  world_pos : @math.Vec2,
  local_pos : @math.Vec2,
  button : MouseButton,
  modifiers : KeyModifiers,
  is_captured : Bool,
  out_events : Array[PointerEvent],
) -> Unit {
  let ev : PointerEvent = {
    pointer_id,
    kind,
    target,
    current_target: target,
    world_pos,
    local_pos,
    target_local_pos: local_pos,
    button,
    modifiers,
    click_count: 0,
    delta_x: 0.0,
    delta_y: 0.0,
    is_captured,
  }
  ignore(self.invoke_node_listeners(ev, out_events))
}

///|
fn PointerRouter::dispatch_bubbling(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  input : PointerInput,
  target : @math.SceneNodeId,
  target_local_pos : @math.Vec2,
  is_captured : Bool,
  out_events : Array[PointerEvent],
) -> Bool {
  let chain : Array[@math.SceneNodeId] = [target]
  let ancs = scene.ancestors(target)
  for i = 0; i < ancs.length(); i = i + 1 {
    chain.push(ancs[i])
  }
  let mut stopped = false
  for i = 0; i < chain.length(); i = i + 1 {
    let cur = chain[i]
    let local_pos = if i == 0 {
      target_local_pos
    } else {
      safe_world_to_local(scene, cur, input.world_pos)
    }
    let ev : PointerEvent = {
      pointer_id: input.pointer_id,
      kind: input.kind,
      target,
      current_target: cur,
      world_pos: input.world_pos,
      local_pos,
      target_local_pos,
      button: input.button,
      modifiers: input.modifiers,
      click_count: input.click_count,
      delta_x: input.delta_x,
      delta_y: input.delta_y,
      is_captured,
    }
    if self.invoke_node_listeners(ev, out_events) {
      stopped = true
      break
    }
  }
  stopped
}

///|
fn PointerRouter::snapshot_capture_local_if_live(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  pointer_id : Int32,
  world_pos : @math.Vec2,
) -> Unit {
  match self.pointers.get(pointer_id) {
    None => ()
    Some(state) =>
      match state.captured_node {
        Some(cap_id) =>
          if scene.contains(cap_id) {
            state.captured_last_local_pos = safe_world_to_local(
              scene, cap_id, world_pos,
            )
          }
        None => ()
      }
  }
}

///|
/// Reconciles `state.hover_path` against `hit_opt` using exact LCA diffing:
/// 1. `Leave` strictly bottom-up (non-bubbling) from `old_path[last]` to
///    `old_path[lca]`, immediately cleaning any dead node bucket after its
///    `Leave` completes (or deferring until later pointers in `sync_hover`
///    finish referencing it).
/// 2. Updates `state.hover_path = new_path`.
/// 3. `Enter` strictly top-down (non-bubbling) from `new_path[lca]` to
///    `new_path[last]`.
fn PointerRouter::reconcile_hover(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  pointer_id : Int32,
  state : PointerState,
  world_pos : @math.Vec2,
  modifiers : KeyModifiers,
  hit_opt : HitTestResult?,
  out_events : Array[PointerEvent],
  later_pointer_ids : Array[Int32],
  later_start_idx : Int32,
  deferred_dead_nodes : Array[@math.SceneNodeId],
) -> Unit {
  let old_path = state.hover_path.copy()
  let new_path : Array[@math.SceneNodeId] = []
  let new_locals : Array[@math.Vec2] = []
  match hit_opt {
    None => ()
    Some(hit) => {
      let entries = hit.path()
      for i = 0; i < entries.length(); i = i + 1 {
        new_path.push(entries[i].node())
        new_locals.push(entries[i].local_pos())
      }
    }
  }
  let min_len = if old_path.length() < new_path.length() {
    old_path.length()
  } else {
    new_path.length()
  }
  let mut lca = 0
  while lca < min_len && old_path[lca] == new_path[lca] {
    lca = lca + 1
  }

  // Leave phase: strictly bottom-up, non-bubbling.
  let mut i = old_path.length() - 1
  while i >= lca {
    let n = old_path[i]
    let local_pos = safe_world_to_local(scene, n, world_pos)
    self.dispatch_non_bubbling(
      pointer_id,
      Leave,
      n,
      world_pos,
      local_pos,
      None,
      modifiers,
      false,
      out_events,
    )
    self.cleanup_or_defer_dead_node(
      scene, n, later_pointer_ids, later_start_idx, deferred_dead_nodes,
    )
    i = i - 1
  }

  state.hover_path = new_path

  // Enter phase: strictly top-down, non-bubbling.
  for j = lca; j < new_path.length(); j = j + 1 {
    let n = new_path[j]
    let local_pos = new_locals[j]
    self.dispatch_non_bubbling(
      pointer_id,
      Enter,
      n,
      world_pos,
      local_pos,
      None,
      modifiers,
      false,
      out_events,
    )
  }
}

///|
/// Routes one host pointer input event through the complete `7 x 3` state
/// machine (`PointerEventKind` x `{no capture, live capture, dead capture}`).
///
/// Directly passing `Enter` or `Leave` as input is a safe no-op returning an
/// empty `DispatchResult` because hover transitions are exclusively derived via
/// LCA diffing.
pub fn PointerRouter::dispatch(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  input : PointerInput,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> DispatchResult {
  match input.kind {
    Enter | Leave => return DispatchResult::empty()
    _ => ()
  }
  let pid = input.pointer_id
  let state = self.get_or_create_pointer(pid)
  let out_events : Array[PointerEvent] = []
  let empty_later : Array[Int32] = []
  let empty_deferred : Array[@math.SceneNodeId] = []

  match state.captured_node {
    // -----------------------------------------------------------------------
    // Scenario A: No active capture.
    // -----------------------------------------------------------------------
    None =>
      match input.kind {
        Move | Down | Up | Wheel => {
          state.last_world_pos = input.world_pos
          state.has_position = true
          state.last_modifiers = input.modifiers
          let hit = hit_test(scene, input.world_pos, options~)
          self.reconcile_hover(
            scene,
            pid,
            state,
            input.world_pos,
            input.modifiers,
            hit,
            out_events,
            empty_later,
            0,
            empty_deferred,
          )
          match hit {
            None =>
              { events: out_events, target: None, propagation_stopped: false, }
            Some(h) => {
              let stopped = self.dispatch_bubbling(
                scene,
                input,
                h.target(),
                h.local_pos(),
                false,
                out_events,
              )
              self.snapshot_capture_local_if_live(scene, pid, input.world_pos)
              {
                events: out_events,
                target: Some(h.target()),
                propagation_stopped: stopped,
              }
            }
          }
        }
        Cancel => {
          state.last_modifiers = input.modifiers
          let cancel_pos = if state.has_position {
            state.last_world_pos
          } else {
            input.world_pos
          }
          let cancel_target : @math.SceneNodeId? = if state.hover_path.is_empty() {
            None
          } else {
            Some(state.hover_path[state.hover_path.length() - 1])
          }
          match cancel_target {
            Some(t) => {
              let local_pos = safe_world_to_local(scene, t, cancel_pos)
              self.dispatch_non_bubbling(
                pid,
                Cancel,
                t,
                cancel_pos,
                local_pos,
                input.button,
                input.modifiers,
                false,
                out_events,
              )
            }
            None => ()
          }
          self.reconcile_hover(
            scene,
            pid,
            state,
            cancel_pos,
            input.modifiers,
            None,
            out_events,
            empty_later,
            0,
            empty_deferred,
          )
          {
            events: out_events,
            target: cancel_target,
            propagation_stopped: false,
          }
        }
        Enter | Leave => DispatchResult::empty()
      }

    // -----------------------------------------------------------------------
    // Scenario B / C: Capture active (live vs. unloaded dead capture).
    // -----------------------------------------------------------------------
    Some(cap_id) =>
      if scene.contains(cap_id) {
        // Scenario B: Live pointer capture.
        match input.kind {
          Move | Down | Wheel => {
            state.last_world_pos = input.world_pos
            state.has_position = true
            state.last_modifiers = input.modifiers
            let target_local = safe_world_to_local(
              scene,
              cap_id,
              input.world_pos,
            )
            state.captured_last_local_pos = target_local
            let stopped = self.dispatch_bubbling(
              scene, input, cap_id, target_local, true, out_events,
            )
            self.snapshot_capture_local_if_live(scene, pid, input.world_pos)
            {
              events: out_events,
              target: Some(cap_id),
              propagation_stopped: stopped,
            }
          }
          Up => {
            state.last_world_pos = input.world_pos
            state.has_position = true
            state.last_modifiers = input.modifiers
            let target_local = safe_world_to_local(
              scene,
              cap_id,
              input.world_pos,
            )
            state.captured_last_local_pos = target_local
            let stopped = self.dispatch_bubbling(
              scene, input, cap_id, target_local, true, out_events,
            )
            if state.captured_node == Some(cap_id) {
              state.captured_node = None
              state.captured_last_local_pos = @math.Vec2::zero()
            }
            if state.captured_node is None {
              let hit = hit_test(scene, input.world_pos, options~)
              self.reconcile_hover(
                scene,
                pid,
                state,
                input.world_pos,
                input.modifiers,
                hit,
                out_events,
                empty_later,
                0,
                empty_deferred,
              )
            } else {
              self.snapshot_capture_local_if_live(scene, pid, input.world_pos)
            }
            {
              events: out_events,
              target: Some(cap_id),
              propagation_stopped: stopped,
            }
          }
          Cancel => {
            state.last_modifiers = input.modifiers
            let cancel_pos = if state.has_position {
              state.last_world_pos
            } else {
              input.world_pos
            }
            let target_local = safe_world_to_local(scene, cap_id, cancel_pos)
            state.captured_node = None
            state.captured_last_local_pos = @math.Vec2::zero()
            self.dispatch_non_bubbling(
              pid,
              Cancel,
              cap_id,
              cancel_pos,
              target_local,
              input.button,
              input.modifiers,
              true,
              out_events,
            )
            self.reconcile_hover(
              scene,
              pid,
              state,
              cancel_pos,
              input.modifiers,
              None,
              out_events,
              empty_later,
              0,
              empty_deferred,
            )
            {
              events: out_events,
              target: Some(cap_id),
              propagation_stopped: false,
            }
          }
          Enter | Leave => DispatchResult::empty()
        }
      } else {
        // Scenario C: Dead capture self-healing (`!scene.contains(cap_id)`).
        let cancel_pos = if state.has_position {
          state.last_world_pos
        } else {
          input.world_pos
        }
        let cancel_local = state.captured_last_local_pos
        match input.kind {
          Cancel => {
            state.last_modifiers = input.modifiers
            state.captured_node = None
            state.captured_last_local_pos = @math.Vec2::zero()
            self.dispatch_non_bubbling(
              pid,
              Cancel,
              cap_id,
              cancel_pos,
              cancel_local,
              input.button,
              input.modifiers,
              true,
              out_events,
            )
            self.reconcile_hover(
              scene,
              pid,
              state,
              cancel_pos,
              input.modifiers,
              None,
              out_events,
              empty_later,
              0,
              empty_deferred,
            )
            ignore(self.remove_node_listeners(cap_id))
            {
              events: out_events,
              target: Some(cap_id),
              propagation_stopped: false,
            }
          }
          Move | Down | Wheel => {
            state.last_world_pos = input.world_pos
            state.has_position = true
            state.last_modifiers = input.modifiers
            state.captured_node = None
            state.captured_last_local_pos = @math.Vec2::zero()
            self.dispatch_non_bubbling(
              pid,
              Cancel,
              cap_id,
              cancel_pos,
              cancel_local,
              input.button,
              input.modifiers,
              true,
              out_events,
            )
            let hit = hit_test(scene, input.world_pos, options~)
            self.reconcile_hover(
              scene,
              pid,
              state,
              input.world_pos,
              input.modifiers,
              hit,
              out_events,
              empty_later,
              0,
              empty_deferred,
            )
            ignore(self.remove_node_listeners(cap_id))
            match hit {
              None =>
                {
                  events: out_events,
                  target: None,
                  propagation_stopped: false,
                }
              Some(h) => {
                let stopped = self.dispatch_bubbling(
                  scene,
                  input,
                  h.target(),
                  h.local_pos(),
                  false,
                  out_events,
                )
                self.snapshot_capture_local_if_live(scene, pid, input.world_pos)
                {
                  events: out_events,
                  target: Some(h.target()),
                  propagation_stopped: stopped,
                }
              }
            }
          }
          Up => {
            state.last_world_pos = input.world_pos
            state.has_position = true
            state.last_modifiers = input.modifiers
            state.captured_node = None
            state.captured_last_local_pos = @math.Vec2::zero()
            self.dispatch_non_bubbling(
              pid,
              Cancel,
              cap_id,
              cancel_pos,
              cancel_local,
              input.button,
              input.modifiers,
              true,
              out_events,
            )
            let hit = hit_test(scene, input.world_pos, options~)
            self.reconcile_hover(
              scene,
              pid,
              state,
              input.world_pos,
              input.modifiers,
              hit,
              out_events,
              empty_later,
              0,
              empty_deferred,
            )
            ignore(self.remove_node_listeners(cap_id))
            // Drag was cancelled due to unload: do NOT deliver Up to newly exposed node.
            { events: out_events, target: None, propagation_stopped: false, }
          }
          Enter | Leave => DispatchResult::empty()
        }
      }
  }
}

///|
fn PointerRouter::sync_single_pointer_internal(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  pid : Int32,
  state : PointerState,
  options : HitTestOptions,
  out_events : Array[PointerEvent],
  later_pointer_ids : Array[Int32],
  later_start_idx : Int32,
  deferred_dead_nodes : Array[@math.SceneNodeId],
) -> Unit {
  match state.captured_node {
    Some(cap_id) =>
      if scene.contains(cap_id) {
        // Live capture keeps hover locked.
        ()
      } else {
        // Dead capture self-healing on stationary sync.
        let cancel_pos = state.last_world_pos
        let cancel_local = state.captured_last_local_pos
        state.captured_node = None
        state.captured_last_local_pos = @math.Vec2::zero()
        self.dispatch_non_bubbling(
          pid,
          Cancel,
          cap_id,
          cancel_pos,
          cancel_local,
          None,
          state.last_modifiers,
          true,
          out_events,
        )
        let hit = if state.has_position {
          hit_test(scene, state.last_world_pos, options~)
        } else {
          None
        }
        self.reconcile_hover(
          scene,
          pid,
          state,
          cancel_pos,
          state.last_modifiers,
          hit,
          out_events,
          later_pointer_ids,
          later_start_idx,
          deferred_dead_nodes,
        )
        self.cleanup_or_defer_dead_node(
          scene, cap_id, later_pointer_ids, later_start_idx, deferred_dead_nodes,
        )
      }
    None =>
      if state.has_position {
        let hit = hit_test(scene, state.last_world_pos, options~)
        self.reconcile_hover(
          scene,
          pid,
          state,
          state.last_world_pos,
          state.last_modifiers,
          hit,
          out_events,
          later_pointer_ids,
          later_start_idx,
          deferred_dead_nodes,
        )
      }
  }
}

///|
/// Re-evaluates hover state (and self-heals any unloaded pointer captures) for
/// all tracked stationary pointers in deterministic ascending `pointer_id`
/// order after scene geometry, scroll, visibility, z-order, or topology
/// mutations.
pub fn PointerRouter::sync_hover(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> DispatchResult {
  let pids : Array[Int32] = []
  self.pointers.each((pid, _) => pids.push(pid))
  pids.sort_by((a, b) => if a < b { -1 } else if a > b { 1 } else { 0 })
  let out_events : Array[PointerEvent] = []
  let deferred_dead_nodes : Array[@math.SceneNodeId] = []
  for i = 0; i < pids.length(); i = i + 1 {
    let pid = pids[i]
    match self.pointers.get(pid) {
      None => ()
      Some(state) =>
        self.sync_single_pointer_internal(
          scene,
          pid,
          state,
          options,
          out_events,
          pids,
          i + 1,
          deferred_dead_nodes,
        )
    }
  }
  for i = 0; i < deferred_dead_nodes.length(); i = i + 1 {
    let dn = deferred_dead_nodes[i]
    if !scene.contains(dn) {
      ignore(self.remove_node_listeners(dn))
    }
  }
  { events: out_events, target: None, propagation_stopped: false, }
}

///|
/// Re-evaluates hover state (and self-heals any unloaded capture) for a single
/// tracked pointer `pointer_id`.
pub fn PointerRouter::sync_hover_for_pointer(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  pointer_id : Int32,
  options~ : HitTestOptions = HitTestOptions::default(),
) -> DispatchResult {
  let state = match self.pointers.get(pointer_id) {
    None => return DispatchResult::empty()
    Some(s) => s
  }
  let out_events : Array[PointerEvent] = []
  let empty_later : Array[Int32] = []
  let empty_deferred : Array[@math.SceneNodeId] = []
  self.sync_single_pointer_internal(
    scene, pointer_id, state, options, out_events, empty_later, 0, empty_deferred,
  )
  {
    events: out_events,
    target: self.hover_target(pointer_id),
    propagation_stopped: false,
  }
}

///|
/// Handles the pointer leaving the host viewport, emitting bottom-up
/// non-bubbling `Leave` events to clear the hover path (while preserving live
/// pointer captures for cross-window drags).
pub fn PointerRouter::pointer_leave_viewport(
  self : PointerRouter,
  scene : @scene.SceneGraph,
  pointer_id : Int32,
) -> DispatchResult {
  let state = match self.pointers.get(pointer_id) {
    None => return DispatchResult::empty()
    Some(s) => s
  }
  let out_events : Array[PointerEvent] = []
  let empty_later : Array[Int32] = []
  let empty_deferred : Array[@math.SceneNodeId] = []
  match state.captured_node {
    Some(cap_id) =>
      if scene.contains(cap_id) {
        // Live capture persists while dragging outside viewport.
        return DispatchResult::empty()
      } else {
        let cancel_pos = state.last_world_pos
        let cancel_local = state.captured_last_local_pos
        state.captured_node = None
        state.captured_last_local_pos = @math.Vec2::zero()
        state.has_position = false
        self.dispatch_non_bubbling(
          pointer_id,
          Cancel,
          cap_id,
          cancel_pos,
          cancel_local,
          None,
          state.last_modifiers,
          true,
          out_events,
        )
        self.reconcile_hover(
          scene,
          pointer_id,
          state,
          cancel_pos,
          state.last_modifiers,
          None,
          out_events,
          empty_later,
          0,
          empty_deferred,
        )
        ignore(self.remove_node_listeners(cap_id))
      }
    None => {
      let leave_pos = state.last_world_pos
      state.has_position = false
      self.reconcile_hover(
        scene,
        pointer_id,
        state,
        leave_pos,
        state.last_modifiers,
        None,
        out_events,
        empty_later,
        0,
        empty_deferred,
      )
    }
  }
  { events: out_events, target: None, propagation_stopped: false, }
}
