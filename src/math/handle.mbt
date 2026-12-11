///|
const MAX_GEN : Int32 = 2147483647

///|
fn next_gen(gen : Int32) -> Int32 {
  if gen <= 0 || gen == MAX_GEN {
    1
  } else {
    gen + 1
  }
}

///|
/// Generational value-type handle identifying a slot in `GenArena`.
///
/// Fields `(index, gen)` are private and no raw `(Int32, Int32)` constructor is
/// exposed so callers cannot forge arbitrary handles. Valid handles always have
/// `gen > 0 && index >= 0`; `SceneNodeId::none()` is the canonical sentinel with
/// `index == 0 && gen == 0`.
#valtype
#derive(Eq, Hash, Debug)
pub struct SceneNodeId {
  priv index : Int32
  priv gen : Int32
}

///|
/// Returns the canonical invalid/empty sentinel handle (`index == 0, gen == 0`).
pub fn SceneNodeId::none() -> SceneNodeId {
  { index: 0, gen: 0 }
}

///|
/// Returns `true` when this handle carries a positive generation and non-negative
/// slot index.
pub fn SceneNodeId::is_valid(self : SceneNodeId) -> Bool {
  self.gen > 0 && self.index >= 0
}

///|
/// Returns `true` when this handle is the empty/invalid sentinel.
pub fn SceneNodeId::is_none(self : SceneNodeId) -> Bool {
  !self.is_valid()
}

///|
/// Read-only slot index of this handle.
pub fn SceneNodeId::index(self : SceneNodeId) -> Int32 {
  self.index
}

///|
/// Read-only generation counter of this handle (`0` for `none()`).
pub fn SceneNodeId::gen(self : SceneNodeId) -> Int32 {
  self.gen
}

///|
/// Packs this handle losslessly into a 64-bit `user_tag` (`(gen << 32) | index`).
/// Invalid handles deterministically encode to `0UL`.
pub fn SceneNodeId::to_u64(self : SceneNodeId) -> UInt64 {
  if !self.is_valid() {
    0UL
  } else {
    let hi = self.gen.reinterpret_as_uint().to_uint64() << 32
    let lo = self.index.reinterpret_as_uint().to_uint64()
    hi | lo
  }
}

///|
/// Unpacks a 64-bit `user_tag` (`(gen << 32) | index`) back into a `SceneNodeId`.
/// Values with `gen <= 0` or `index < 0` are normalized to `SceneNodeId::none()`.
pub fn SceneNodeId::from_u64(raw : UInt64) -> SceneNodeId {
  let gen = (raw >> 32).to_uint().reinterpret_as_int()
  let index = (raw & 0xFFFF_FFFFUL).to_uint().reinterpret_as_int()
  if gen <= 0 || index < 0 {
    SceneNodeId::none()
  } else {
    { index, gen }
  }
}

///|
priv struct ArenaSlot[T] {
  mut value : T?
  mut gen : Int32
}

///|
/// Acyclic generational slot pool keyed by `SceneNodeId`.
///
/// Removing an entry or calling `clear()` advances slot generations (skipping
/// `0`) so stale handles from prior lifetimes are rejected without ABA aliasing.
pub struct GenArena[T] {
  priv slots : Array[ArenaSlot[T]]
  priv free_list : Array[Int32]
  priv mut active : Int32
}

///|
/// Creates an empty `GenArena`.
pub fn[T] GenArena::new() -> GenArena[T] {
  { slots: [], free_list: [], active: 0 }
}

///|
fn[T] GenArena::reserve_slot(self : GenArena[T]) -> (Int32, Int32) {
  match self.free_list.pop() {
    Some(index) => (index, self.slots[index].gen)
    None => {
      let index = self.slots.length()
      self.slots.push({ value: None, gen: 1 })
      (index, 1)
    }
  }
}

///|
/// Allocates a new slot storing `value` and returns its generational handle.
pub fn[T] GenArena::alloc(self : GenArena[T], value : T) -> SceneNodeId {
  let (index, gen) = self.reserve_slot()
  self.slots[index].value = Some(value)
  self.active = self.active + 1
  { index, gen }
}

///|
/// Allocates a slot whose handle is passed into `f` to construct the stored
/// value.
///
/// The reserved slot stays unavailable to re-entrant allocations until `f`
/// returns, preventing slot aliasing if `f` allocates additional entries.
pub fn[T] GenArena::alloc_with(
  self : GenArena[T],
  f : (SceneNodeId) -> T,
) -> SceneNodeId {
  let (index, gen) = self.reserve_slot()
  let id : SceneNodeId = { index, gen }
  let value = f(id)
  self.slots[index].value = Some(value)
  self.active = self.active + 1
  id
}

///|
/// Returns the value stored at `id`, or `None` if `id` is invalid, out of
/// bounds, stale, or vacant.
pub fn[T] GenArena::get(self : GenArena[T], id : SceneNodeId) -> T? {
  if !id.is_valid() || id.index >= self.slots.length() {
    return None
  }
  let slot = self.slots[id.index]
  if slot.gen != id.gen {
    return None
  }
  slot.value
}

///|
/// Replaces the value stored at `id`. Returns `false` if `id` is not currently
/// live.
pub fn[T] GenArena::set(
  self : GenArena[T],
  id : SceneNodeId,
  value : T,
) -> Bool {
  if !id.is_valid() || id.index >= self.slots.length() {
    return false
  }
  let slot = self.slots[id.index]
  if slot.gen != id.gen {
    return false
  }
  match slot.value {
    Some(_) => {
      slot.value = Some(value)
      true
    }
    None => false
  }
}

///|
/// Updates the live value at `id` by applying `f`. Returns `false` if `id` is
/// not live (or becomes non-live during `f`).
pub fn[T] GenArena::update(
  self : GenArena[T],
  id : SceneNodeId,
  f : (T) -> T,
) -> Bool {
  if !id.is_valid() || id.index >= self.slots.length() {
    return false
  }
  let slot = self.slots[id.index]
  if slot.gen != id.gen {
    return false
  }
  match slot.value {
    Some(cur) => {
      let updated = f(cur)
      let live_slot = self.slots[id.index]
      if live_slot.gen != id.gen {
        return false
      }
      match live_slot.value {
        Some(_) => {
          live_slot.value = Some(updated)
          true
        }
        None => false
      }
    }
    None => false
  }
}

///|
/// Removes and returns the value at `id`, advancing its slot generation so the
/// handle cannot alias future allocations.
pub fn[T] GenArena::remove(self : GenArena[T], id : SceneNodeId) -> T? {
  if !id.is_valid() || id.index >= self.slots.length() {
    return None
  }
  let slot = self.slots[id.index]
  if slot.gen != id.gen {
    return None
  }
  match slot.value {
    Some(old) => {
      slot.value = None
      slot.gen = next_gen(slot.gen)
      self.free_list.push(id.index)
      self.active = self.active - 1
      Some(old)
    }
    None => None
  }
}

///|
/// Returns `true` when `id` refers to a currently live entry in the arena.
pub fn[T] GenArena::contains(self : GenArena[T], id : SceneNodeId) -> Bool {
  if !id.is_valid() || id.index >= self.slots.length() {
    return false
  }
  let slot = self.slots[id.index]
  if slot.gen != id.gen {
    return false
  }
  match slot.value {
    Some(_) => true
    None => false
  }
}

///|
/// Number of currently live entries in the arena.
pub fn[T] GenArena::active_count(self : GenArena[T]) -> Int32 {
  self.active
}

///|
/// Returns `true` when no live entries remain in the arena.
pub fn[T] GenArena::is_empty(self : GenArena[T]) -> Bool {
  self.active == 0
}

///|
/// Total number of allocated backing slots (live plus reusable free slots).
pub fn[T] GenArena::capacity(self : GenArena[T]) -> Int32 {
  self.slots.length()
}

///|
/// Removes all live entries while retaining slot generations and advancing each
/// previously occupied slot's generation so all prior handles become stale.
pub fn[T] GenArena::clear(self : GenArena[T]) -> Unit {
  for i = 0; i < self.slots.length(); i = i + 1 {
    let slot = self.slots[i]
    match slot.value {
      Some(_) => {
        slot.value = None
        slot.gen = next_gen(slot.gen)
        self.free_list.push(i)
      }
      None => ()
    }
  }
  self.active = 0
}

///|
/// Iterates over every currently live `(SceneNodeId, T)` entry in ascending
/// slot index order.
pub fn[T] GenArena::each(
  self : GenArena[T],
  f : (SceneNodeId, T) -> Unit,
) -> Unit {
  for i = 0; i < self.slots.length(); i = i + 1 {
    let slot = self.slots[i]
    match slot.value {
      Some(v) => f({ index: i, gen: slot.gen }, v)
      None => ()
    }
  }
}

///|
/// Collects all currently live handles in ascending slot index order.
pub fn[T] GenArena::ids(self : GenArena[T]) -> Array[SceneNodeId] {
  let out : Array[SceneNodeId] = Array(capacity=self.active)
  for i = 0; i < self.slots.length(); i = i + 1 {
    let slot = self.slots[i]
    match slot.value {
      Some(_) => out.push({ index: i, gen: slot.gen })
      None => ()
    }
  }
  out
}
