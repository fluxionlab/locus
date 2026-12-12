///|
fn sanitize_finite_double(v : Double) -> Double {
  if !v.is_finite() || v == 0.0 {
    0.0
  } else {
    v
  }
}

///|
fn sanitize_click_count(count : Int32) -> Int32 {
  if count < 0 {
    0
  } else {
    count
  }
}

///|
/// Pointer button identifier supporting desktop mouse buttons (none, primary,
/// secondary, middle, and side navigation buttons).
#derive(Eq, Hash, Debug)
pub(all) enum MouseButton {
  None
  Left
  Right
  Middle
  Back
  Forward
}

///|
/// Snapshot of active keyboard modifier keys accompanying a pointer event.
#derive(Eq, Hash, Debug)
pub struct KeyModifiers {
  priv shift : Bool
  priv ctrl : Bool
  priv alt : Bool
  priv meta : Bool
}

///|
/// Returns empty keyboard modifiers (`shift = ctrl = alt = meta = false`).
pub fn KeyModifiers::none() -> KeyModifiers {
  { shift: false, ctrl: false, alt: false, meta: false, }
}

///|
/// Constructs a `KeyModifiers` snapshot.
pub fn KeyModifiers::new(
  shift~ : Bool = false,
  ctrl~ : Bool = false,
  alt~ : Bool = false,
  meta~ : Bool = false,
) -> KeyModifiers {
  { shift, ctrl, alt, meta, }
}

///|
/// Whether the Shift modifier is active.
pub fn KeyModifiers::shift(self : KeyModifiers) -> Bool {
  self.shift
}

///|
/// Whether the Control modifier is active.
pub fn KeyModifiers::ctrl(self : KeyModifiers) -> Bool {
  self.ctrl
}

///|
/// Whether the Alt / Option modifier is active.
pub fn KeyModifiers::alt(self : KeyModifiers) -> Bool {
  self.alt
}

///|
/// Whether the Meta / Command / Super modifier is active.
pub fn KeyModifiers::meta(self : KeyModifiers) -> Bool {
  self.meta
}

///|
/// Returns `true` when no modifier keys are held.
pub fn KeyModifiers::is_empty(self : KeyModifiers) -> Bool {
  !self.shift && !self.ctrl && !self.alt && !self.meta
}

///|
/// Discriminant of the 7 pointer event kinds routed by `PointerRouter`.
///
/// `Down`, `Move`, `Up`, and `Wheel` bubble upward along the ancestor chain;
/// `Cancel`, `Enter`, and `Leave` are delivered directly without bubbling.
#derive(Eq, Hash, Debug)
pub(all) enum PointerEventKind {
  Down
  Move
  Up
  Wheel
  Cancel
  Enter
  Leave
}

///|
/// Returns `true` for bubbling event kinds (`Down`, `Move`, `Up`, `Wheel`),
/// and `false` for non-bubbling kinds (`Cancel`, `Enter`, `Leave`).
pub fn PointerEventKind::bubbles(self : PointerEventKind) -> Bool {
  match self {
    Down | Move | Up | Wheel => true
    Cancel | Enter | Leave => false
  }
}

///|
/// Sanitized host pointer input fed into `PointerRouter::dispatch`.
///
/// All numeric fields are guaranteed finite with `-0.0` canonicalized to `0.0`
/// and `click_count` clamped to `>= 0`.
#derive(Eq, Debug)
pub struct PointerInput {
  priv pointer_id : Int32
  priv kind : PointerEventKind
  priv world_pos : @math.Vec2
  priv button : MouseButton
  priv modifiers : KeyModifiers
  priv click_count : Int32
  priv delta_x : Double
  priv delta_y : Double
}

///|
/// General constructor for `PointerInput` with sanitized `click_count`,
/// `delta_x`, and `delta_y`.
pub fn PointerInput::new(
  kind : PointerEventKind,
  world_pos : @math.Vec2,
  pointer_id~ : Int32 = 0,
  button~ : MouseButton = MouseButton::None,
  modifiers~ : KeyModifiers = KeyModifiers::none(),
  click_count~ : Int32 = 0,
  delta_x~ : Double = 0.0,
  delta_y~ : Double = 0.0,
) -> PointerInput {
  {
    pointer_id,
    kind,
    world_pos,
    button,
    modifiers,
    click_count: sanitize_click_count(click_count),
    delta_x: sanitize_finite_double(delta_x),
    delta_y: sanitize_finite_double(delta_y),
  }
}

///|
/// Constructs a `PointerEventKind::Down` input event.
pub fn PointerInput::down(
  world_pos : @math.Vec2,
  pointer_id~ : Int32 = 0,
  button~ : MouseButton = MouseButton::Left,
  modifiers~ : KeyModifiers = KeyModifiers::none(),
  click_count~ : Int32 = 1,
) -> PointerInput {
  {
    pointer_id,
    kind: Down,
    world_pos,
    button,
    modifiers,
    click_count: sanitize_click_count(click_count),
    delta_x: 0.0,
    delta_y: 0.0,
  }
}

///|
/// Constructs a `PointerEventKind::Move` input event.
pub fn PointerInput::move_to(
  world_pos : @math.Vec2,
  pointer_id~ : Int32 = 0,
  button~ : MouseButton = MouseButton::None,
  modifiers~ : KeyModifiers = KeyModifiers::none(),
) -> PointerInput {
  {
    pointer_id,
    kind: Move,
    world_pos,
    button,
    modifiers,
    click_count: 0,
    delta_x: 0.0,
    delta_y: 0.0,
  }
}

///|
/// Constructs a `PointerEventKind::Up` input event.
pub fn PointerInput::up(
  world_pos : @math.Vec2,
  pointer_id~ : Int32 = 0,
  button~ : MouseButton = MouseButton::Left,
  modifiers~ : KeyModifiers = KeyModifiers::none(),
  click_count~ : Int32 = 1,
) -> PointerInput {
  {
    pointer_id,
    kind: Up,
    world_pos,
    button,
    modifiers,
    click_count: sanitize_click_count(click_count),
    delta_x: 0.0,
    delta_y: 0.0,
  }
}

///|
/// Constructs a `PointerEventKind::Wheel` input event with sanitized wheel
/// deltas.
pub fn PointerInput::wheel(
  world_pos : @math.Vec2,
  delta_x : Double,
  delta_y : Double,
  pointer_id~ : Int32 = 0,
  modifiers~ : KeyModifiers = KeyModifiers::none(),
) -> PointerInput {
  {
    pointer_id,
    kind: Wheel,
    world_pos,
    button: None,
    modifiers,
    click_count: 0,
    delta_x: sanitize_finite_double(delta_x),
    delta_y: sanitize_finite_double(delta_y),
  }
}

///|
/// Constructs a `PointerEventKind::Cancel` input event.
pub fn PointerInput::cancel(
  world_pos~ : @math.Vec2 = @math.Vec2::zero(),
  pointer_id~ : Int32 = 0,
  modifiers~ : KeyModifiers = KeyModifiers::none(),
) -> PointerInput {
  {
    pointer_id,
    kind: Cancel,
    world_pos,
    button: None,
    modifiers,
    click_count: 0,
    delta_x: 0.0,
    delta_y: 0.0,
  }
}

///|
/// Pointer identifier (`Int32`) distinguishing concurrent mouse/touch/pen inputs.
pub fn PointerInput::pointer_id(self : PointerInput) -> Int32 {
  self.pointer_id
}

///|
/// Event kind discriminant.
pub fn PointerInput::kind(self : PointerInput) -> PointerEventKind {
  self.kind
}

///|
/// Finite world-space pointer position in logical pixels.
pub fn PointerInput::world_pos(self : PointerInput) -> @math.Vec2 {
  self.world_pos
}

///|
/// Mouse button associated with this input.
pub fn PointerInput::button(self : PointerInput) -> MouseButton {
  self.button
}

///|
/// Keyboard modifier snapshot.
pub fn PointerInput::modifiers(self : PointerInput) -> KeyModifiers {
  self.modifiers
}

///|
/// Non-negative multi-click count (`0`, `1`, `2`, `3`, ...).
pub fn PointerInput::click_count(self : PointerInput) -> Int32 {
  self.click_count
}

///|
/// Sanitized finite horizontal wheel delta.
pub fn PointerInput::delta_x(self : PointerInput) -> Double {
  self.delta_x
}

///|
/// Sanitized finite vertical wheel delta.
pub fn PointerInput::delta_y(self : PointerInput) -> Double {
  self.delta_y
}

///|
/// Immutable dispatched pointer event snapshot delivered to listeners and
/// recorded in `DispatchResult`.
///
/// `local_pos()` expresses `world_pos()` in `current_target()`'s `W_self` local
/// coordinate space, while `target_local_pos()` expresses it in `target()`'s
/// `W_self` local coordinate space.
#derive(Eq, Debug)
pub struct PointerEvent {
  priv pointer_id : Int32
  priv kind : PointerEventKind
  priv target : @math.SceneNodeId
  priv current_target : @math.SceneNodeId
  priv world_pos : @math.Vec2
  priv local_pos : @math.Vec2
  priv target_local_pos : @math.Vec2
  priv button : MouseButton
  priv modifiers : KeyModifiers
  priv click_count : Int32
  priv delta_x : Double
  priv delta_y : Double
  priv is_captured : Bool
}

///|
/// Pointer identifier that originated this event.
pub fn PointerEvent::pointer_id(self : PointerEvent) -> Int32 {
  self.pointer_id
}

///|
/// Dispatched event kind.
pub fn PointerEvent::kind(self : PointerEvent) -> PointerEventKind {
  self.kind
}

///|
/// Whether this event kind bubbles.
pub fn PointerEvent::bubbles(self : PointerEvent) -> Bool {
  self.kind.bubbles()
}

///|
/// Primary event target node (hit target or captured node).
pub fn PointerEvent::target(self : PointerEvent) -> @math.SceneNodeId {
  self.target
}

///|
/// Node currently receiving this event along the dispatch/bubbling path.
pub fn PointerEvent::current_target(self : PointerEvent) -> @math.SceneNodeId {
  self.current_target
}

///|
/// Finite world-space pointer position in logical pixels.
pub fn PointerEvent::world_pos(self : PointerEvent) -> @math.Vec2 {
  self.world_pos
}

///|
/// Pointer position in `current_target()`'s `W_self` local coordinate space
/// (`Vec2::zero()` when the transform is singular or the node is detached).
pub fn PointerEvent::local_pos(self : PointerEvent) -> @math.Vec2 {
  self.local_pos
}

///|
/// Pointer position in `target()`'s `W_self` local coordinate space.
pub fn PointerEvent::target_local_pos(self : PointerEvent) -> @math.Vec2 {
  self.target_local_pos
}

///|
/// Mouse button associated with this event.
pub fn PointerEvent::button(self : PointerEvent) -> MouseButton {
  self.button
}

///|
/// Keyboard modifier snapshot.
pub fn PointerEvent::modifiers(self : PointerEvent) -> KeyModifiers {
  self.modifiers
}

///|
/// Non-negative multi-click count.
pub fn PointerEvent::click_count(self : PointerEvent) -> Int32 {
  self.click_count
}

///|
/// Horizontal wheel delta (finite, `-0.0` canonicalized to `0.0`).
pub fn PointerEvent::delta_x(self : PointerEvent) -> Double {
  self.delta_x
}

///|
/// Vertical wheel delta (finite, `-0.0` canonicalized to `0.0`).
pub fn PointerEvent::delta_y(self : PointerEvent) -> Double {
  self.delta_y
}

///|
/// Whether this event was routed via active pointer capture.
pub fn PointerEvent::is_captured(self : PointerEvent) -> Bool {
  self.is_captured
}

///|
/// Mutable per-layer dispatch context passed to pointer event listener
/// callbacks, allowing propagation control without exposing router internals.
pub struct PointerEventContext {
  priv event : PointerEvent
  priv mut propagation_stopped : Bool
  priv mut immediate_propagation_stopped : Bool
}

///|
fn PointerEventContext::new(event : PointerEvent) -> PointerEventContext {
  { event, propagation_stopped: false, immediate_propagation_stopped: false, }
}

///|
/// Immutable `PointerEvent` snapshot for the current dispatch step.
pub fn PointerEventContext::event(self : PointerEventContext) -> PointerEvent {
  self.event
}

///|
/// Stops further upward bubbling after listeners on `current_target()` finish.
pub fn PointerEventContext::stop_propagation(
  self : PointerEventContext,
) -> Unit {
  self.propagation_stopped = true
}

///|
/// Returns `true` if `stop_propagation()` or `stop_immediate_propagation()` was
/// called during this dispatch step.
pub fn PointerEventContext::is_propagation_stopped(
  self : PointerEventContext,
) -> Bool {
  self.propagation_stopped
}

///|
/// Immediately stops both remaining listeners on `current_target()` and any
/// upward bubbling.
pub fn PointerEventContext::stop_immediate_propagation(
  self : PointerEventContext,
) -> Unit {
  self.propagation_stopped = true
  self.immediate_propagation_stopped = true
}

///|
/// Returns `true` if `stop_immediate_propagation()` was called during this
/// dispatch step.
pub fn PointerEventContext::is_immediate_propagation_stopped(
  self : PointerEventContext,
) -> Bool {
  self.immediate_propagation_stopped
}

///|
/// Ordered summary returned by `PointerRouter::dispatch`,
/// `PointerRouter::sync_hover`, `PointerRouter::sync_hover_for_pointer`, and
/// `PointerRouter::pointer_leave_viewport`.
#derive(Eq, Debug)
pub struct DispatchResult {
  priv events : Array[PointerEvent]
  priv target : @math.SceneNodeId?
  priv propagation_stopped : Bool
}

///|
fn DispatchResult::empty() -> DispatchResult {
  { events: [], target: None, propagation_stopped: false, }
}

///|
/// Defensive copy of all `PointerEvent`s emitted in exact dispatch order.
pub fn DispatchResult::events(self : DispatchResult) -> Array[PointerEvent] {
  self.events.copy()
}

///|
/// Primary target node of the input event, if any.
pub fn DispatchResult::target(self : DispatchResult) -> @math.SceneNodeId? {
  self.target
}

///|
/// Whether `stop_propagation()` (or `stop_immediate_propagation()`) stopped
/// bubbling of the primary event.
pub fn DispatchResult::propagation_stopped(self : DispatchResult) -> Bool {
  self.propagation_stopped
}

///|
/// Opaque value-type handle identifying a registered pointer listener on
/// `PointerRouter`. No raw public constructor is exposed.
#valtype
#derive(Eq, Hash, Debug)
pub struct ListenerHandle {
  priv id : Int32
}

///|
fn ListenerHandle::from_id(id : Int32) -> ListenerHandle {
  if id <= 0 {
    { id: 0, }
  } else {
    { id, }
  }
}

///|
/// Canonical empty/invalid `ListenerHandle` sentinel.
pub fn ListenerHandle::none() -> ListenerHandle {
  { id: 0, }
}

///|
/// Returns `true` when this handle identifies a non-empty registration.
pub fn ListenerHandle::is_valid(self : ListenerHandle) -> Bool {
  self.id > 0
}

///|
/// Returns `true` when this handle is the canonical empty sentinel.
pub fn ListenerHandle::is_none(self : ListenerHandle) -> Bool {
  !self.is_valid()
}

///|
/// Runtime retention diagnostics snapshot for `PointerRouter`.
///
/// `is_clean()` verifies that zero listeners and zero `@delta` listener child
/// scopes remain retained. Pointer state and captures may outlive a listener's
/// owner. Use `is_strictly_clean()` after `PointerRouter::dispose()`.
#derive(Eq, Debug)
pub struct RouterDiagnostics {
  active_listeners : Int32
  active_listener_scopes : Int32
  active_pointers : Int32
  active_captures : Int32
}

///|
/// Returns `true` when zero active listeners and zero active `@delta` listener
/// scopes remain retained.
pub fn RouterDiagnostics::is_clean(self : RouterDiagnostics) -> Bool {
  self.active_listeners == 0 && self.active_listener_scopes == 0
}

///|
/// Requires all listeners, listener scopes, pointers and captures to be gone.
pub fn RouterDiagnostics::is_strictly_clean(self : RouterDiagnostics) -> Bool {
  self.is_clean() && self.active_pointers == 0 && self.active_captures == 0
}
