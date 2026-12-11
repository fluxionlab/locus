///|
/// Little-endian wire frame magic (`"LCDS"` = `0x4C, 0x43, 0x44, 0x53`).
pub const WIRE_MAGIC : UInt32 = 0x5344434CU

///|
/// Current wire protocol format version.
pub const WIRE_VERSION : Int32 = 1

///|
/// Fixed little-endian frame header size in bytes (`24 % 8 == 0`).
pub const WIRE_HEADER_BYTES : Int32 = 24

///|
/// Fixed size of a serialized `Rect` in bytes (`4 * f64 = 32`, `32 % 8 == 0`).
pub const WIRE_RECT_BYTES : Int32 = 32

///|
/// Required natural byte alignment for the frame header, damage rects, every
/// command record, and all 64-bit / `Double` fields.
pub const WIRE_ALIGNMENT : Int32 = 8

///|
/// Header flag bit indicating cumulative pixel-grid snapping was enabled.
pub const WIRE_FLAG_PIXEL_SNAPPED : Int32 = 1

///|
const OP_PUSH_TRANSFORM : Int32 = 1

///|
const OP_POP_TRANSFORM : Int32 = 2

///|
const OP_PUSH_CLIP_RECT : Int32 = 3

///|
const OP_PUSH_CLIP_ROUNDED_RECT : Int32 = 4

///|
const OP_PUSH_CLIP_PATH : Int32 = 5

///|
const OP_POP_CLIP : Int32 = 6

///|
const OP_PUSH_OPACITY_LAYER : Int32 = 7

///|
const OP_POP_OPACITY_LAYER : Int32 = 8

///|
const OP_DRAW_RECT_FILL : Int32 = 9

///|
const OP_DRAW_RECT_STROKE : Int32 = 10

///|
const OP_DRAW_ROUNDED_RECT_FILL : Int32 = 11

///|
const OP_DRAW_ROUNDED_RECT_STROKE : Int32 = 12

///|
const OP_DRAW_BOX_SHADOW : Int32 = 13

///|
const OP_DRAW_PATH_FILL : Int32 = 14

///|
const OP_DRAW_PATH_STROKE : Int32 = 15

///|
const OP_DRAW_TEXT_RUN : Int32 = 16

///|
const OP_DRAW_IMAGE : Int32 = 17

///|
const OP_MIN : Int32 = 1

///|
const OP_MAX : Int32 = 17

///|
const WIRE_RECORD_HEADER_BYTES : Int32 = 8

///|
const WIRE_VEC2_BYTES : Int32 = 16

///|
const WIRE_CORNER_RADII_BYTES : Int32 = 64

///|
const WIRE_ROUNDED_RECT_BYTES : Int32 = 96

///|
const WIRE_TRANSFORM_BYTES : Int32 = 48

///|
const WIRE_COLOR_BYTES : Int32 = 32

///|
const WIRE_GRADIENT_STOP_BYTES : Int32 = 40

///|
const WIRE_STROKE_HEADER_BYTES : Int32 = 32

///|
const WIRE_BOX_SHADOW_BYTES : Int32 = 72

///|
/// Structured error returned by `decode_frame` and `inspect_wire_layout` on
/// malformed, truncated, unaligned, out-of-range, or stack-unbalanced wire
/// frames.
#derive(Eq, Debug)
pub(all) enum WireError {
  TruncatedHeader
  InvalidMagic(UInt32)
  UnsupportedVersion(Int32)
  InvalidFlags(Int32)
  UnalignedLength(Int32)
  LengthMismatch(expected~ : Int32, actual~ : Int32)
  NegativeCount(Int32)
  TruncatedPayload(offset~ : Int32)
  UnalignedRecord(offset~ : Int32, record_bytes~ : Int32)
  RecordLengthMismatch(offset~ : Int32, expected~ : Int32, actual~ : Int32)
  NonZeroPadding(offset~ : Int32)
  UnknownOpcode(offset~ : Int32, opcode~ : Int32)
  InvalidEnumTag(offset~ : Int32, tag~ : Int32)
  NonFiniteFloat(offset~ : Int32)
  InvalidValue(offset~ : Int32)
  TrailingBytes(offset~ : Int32)
  UnbalancedStack(StackBalanceError)
}

///|
/// Decoded 24-byte fixed little-endian wire frame header.
#derive(Eq, Debug)
pub struct WireHeader {
  priv magic : UInt32
  priv version : Int32
  priv damage_count : Int32
  priv command_count : Int32
  priv byte_length : Int32
  priv flags : Int32
}

///|
/// Magic number (`WIRE_MAGIC`).
pub fn WireHeader::magic(self : WireHeader) -> UInt32 {
  self.magic
}

///|
/// Protocol version (`WIRE_VERSION`).
pub fn WireHeader::version(self : WireHeader) -> Int32 {
  self.version
}

///|
/// Number of serialized damage rectangles (`>= 0`).
pub fn WireHeader::damage_count(self : WireHeader) -> Int32 {
  self.damage_count
}

///|
/// Number of serialized `RenderOp` records (`>= 0`).
pub fn WireHeader::command_count(self : WireHeader) -> Int32 {
  self.command_count
}

///|
/// Total frame byte length (`>= 24` and `% 8 == 0`).
pub fn WireHeader::byte_length(self : WireHeader) -> Int32 {
  self.byte_length
}

///|
/// Header bitflags (`0` or `WIRE_FLAG_PIXEL_SNAPPED`).
pub fn WireHeader::flags(self : WireHeader) -> Int32 {
  self.flags
}

///|
/// Returns `true` when `WIRE_FLAG_PIXEL_SNAPPED` is set in `flags`.
pub fn WireHeader::is_pixel_snapped(self : WireHeader) -> Bool {
  (self.flags & WIRE_FLAG_PIXEL_SNAPPED) != 0
}

///|
/// Byte span of a single serialized command record returned by
/// `inspect_wire_layout`.
#derive(Eq, Debug)
pub struct WireRecordSpan {
  priv opcode : Int32
  priv byte_offset : Int32
  priv record_bytes : Int32
}

///|
/// Command opcode (`1..=17`).
pub fn WireRecordSpan::opcode(self : WireRecordSpan) -> Int32 {
  self.opcode
}

///|
/// Byte offset of this record from the start of the frame buffer (`% 8 == 0`).
pub fn WireRecordSpan::byte_offset(self : WireRecordSpan) -> Int32 {
  self.byte_offset
}

///|
/// Total byte length of this record including its 8-byte header
/// (`>= 8` and `% 8 == 0`).
pub fn WireRecordSpan::record_bytes(self : WireRecordSpan) -> Int32 {
  self.record_bytes
}

///|
/// Returns `true` iff this span satisfies 8-byte natural alignment.
pub fn WireRecordSpan::is_aligned(self : WireRecordSpan) -> Bool {
  self.byte_offset >= WIRE_HEADER_BYTES &&
  self.byte_offset % WIRE_ALIGNMENT == 0 &&
  self.record_bytes >= WIRE_RECORD_HEADER_BYTES &&
  self.record_bytes % WIRE_ALIGNMENT == 0
}
