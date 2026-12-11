///|
/// Value-type external resource handle referencing a host-shaped text run
/// (`fluxionlab/layout` / L3 native shaper).
///
/// All non-positive raw values (`<= 0`) normalize to the canonical invalid
/// sentinel `ShapedTextId::none()` (`0`), ensuring `Eq` and `Hash` consistency
/// across all invalid states.
#valtype
#derive(Eq, Hash, Debug)
pub struct ShapedTextId {
  priv raw : Int32
}

///|
/// Returns the canonical empty/invalid `ShapedTextId` (`0`).
pub fn ShapedTextId::none() -> ShapedTextId {
  { raw: 0 }
}

///|
/// Constructs a `ShapedTextId` from a raw `Int32`. Any value `<= 0` is
/// normalized to `ShapedTextId::none()`.
pub fn ShapedTextId::from_raw(raw : Int32) -> ShapedTextId {
  if raw <= 0 {
    { raw: 0 }
  } else {
    { raw, }
  }
}

///|
/// Returns the canonicalized `Int32` identifier (`0` for `none()`).
pub fn ShapedTextId::to_raw(self : ShapedTextId) -> Int32 {
  self.raw
}

///|
/// Returns `true` when this handle identifies a valid positive shaped text id.
pub fn ShapedTextId::is_valid(self : ShapedTextId) -> Bool {
  self.raw > 0
}

///|
/// Returns `true` when this handle is the canonical empty/invalid sentinel.
pub fn ShapedTextId::is_none(self : ShapedTextId) -> Bool {
  !self.is_valid()
}

///|
/// Value-type external resource handle referencing a host-managed image texture.
///
/// All non-positive raw values (`<= 0`) normalize to the canonical invalid
/// sentinel `ImageId::none()` (`0`), ensuring `Eq` and `Hash` consistency
/// across all invalid states.
#valtype
#derive(Eq, Hash, Debug)
pub struct ImageId {
  priv raw : Int32
}

///|
/// Returns the canonical empty/invalid `ImageId` (`0`).
pub fn ImageId::none() -> ImageId {
  { raw: 0 }
}

///|
/// Constructs an `ImageId` from a raw `Int32`. Any value `<= 0` is normalized
/// to `ImageId::none()`.
pub fn ImageId::from_raw(raw : Int32) -> ImageId {
  if raw <= 0 {
    { raw: 0 }
  } else {
    { raw, }
  }
}

///|
/// Returns the canonicalized `Int32` identifier (`0` for `none()`).
pub fn ImageId::to_raw(self : ImageId) -> Int32 {
  self.raw
}

///|
/// Returns `true` when this handle identifies a valid positive image id.
pub fn ImageId::is_valid(self : ImageId) -> Bool {
  self.raw > 0
}

///|
/// Returns `true` when this handle is the canonical empty/invalid sentinel.
pub fn ImageId::is_none(self : ImageId) -> Bool {
  !self.is_valid()
}
