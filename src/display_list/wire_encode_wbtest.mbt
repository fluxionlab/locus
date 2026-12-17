///|
test "whitebox: Int64 checked wire length arithmetic exact boundaries and overflow traps" {
  // Exact 8-byte aligned positive Int32 ceiling: 0x7FFF_FFF8 = 2_147_483_640.
  assert_eq(MAX_ALIGNED_WIRE_BYTES_I64, 2_147_483_640L)
  assert_eq(MAX_ALIGNED_WIRE_BYTES_I64 % 8L, 0L)

  // try_add_wire_bytes_i64 normal, exact boundary, overflow, and negative checks.
  assert_eq(try_add_wire_bytes_i64(0L, 24L), Some(24L))
  assert_eq(
    try_add_wire_bytes_i64(MAX_ALIGNED_WIRE_BYTES_I64 - 8L, 8L),
    Some(MAX_ALIGNED_WIRE_BYTES_I64),
  )
  assert_eq(
    checked_add_wire_bytes_i64(MAX_ALIGNED_WIRE_BYTES_I64 - 8L, 8L),
    MAX_ALIGNED_WIRE_BYTES_I64,
  )
  assert_eq(
    try_add_wire_bytes_i64(MAX_ALIGNED_WIRE_BYTES_I64, 0L),
    Some(MAX_ALIGNED_WIRE_BYTES_I64),
  )
  assert_eq(try_add_wire_bytes_i64(MAX_ALIGNED_WIRE_BYTES_I64, 8L), None)
  // Two sub-limit records whose sum crosses 0x7FFF_FFF8 (would wrap negative in Int32).
  assert_eq(try_add_wire_bytes_i64(0x4000_0000L, 0x4000_0000L), None)
  // Single record above ceiling.
  assert_eq(try_add_wire_bytes_i64(24L, 0x8000_0000L), None)
  assert_eq(try_add_wire_bytes_i64(-1L, 8L), None)
  assert_eq(try_add_wire_bytes_i64(8L, -1L), None)

  // try_mul_wire_bytes_i64 & try_damage_section_bytes_i64:
  // Max valid damage_count with 0 ops: 24 + 67_108_863 * 32 = 2_147_483_640.
  assert_eq(try_damage_section_bytes_i64(0), Some(24L))
  assert_eq(
    try_damage_section_bytes_i64(67_108_863),
    Some(MAX_ALIGNED_WIRE_BYTES_I64),
  )
  assert_eq(
    checked_damage_section_bytes_i64(67_108_863),
    MAX_ALIGNED_WIRE_BYTES_I64,
  )
  // Next damage_count overflows ceiling (24 + 67_108_864 * 32 = 2_147_483_672).
  assert_eq(try_damage_section_bytes_i64(67_108_864), None)
  // 32-bit multiplication wraparound trap: 0x0800_0000 * 32 == 0 in Int32.
  assert_eq(try_damage_section_bytes_i64(0x0800_0000), None)
  assert_eq(
    try_mul_wire_bytes_i64(0x0800_0000, WIRE_RECT_BYTES.to_int64()),
    None,
  )
  assert_eq(try_damage_section_bytes_i64(-1), None)

  // Gradient stop multiplication boundary (40 bytes per stop):
  // 53_687_091 * 40 == 2_147_483_640 (fits mul ceiling, overflows when adding 40B LinearGradient header).
  assert_eq(
    try_mul_wire_bytes_i64(53_687_090, WIRE_GRADIENT_STOP_BYTES.to_int64()),
    Some(2_147_483_600L),
  )
  assert_eq(
    try_add_wire_bytes_i64(40L, 2_147_483_600L),
    Some(MAX_ALIGNED_WIRE_BYTES_I64),
  )
  assert_eq(
    try_mul_wire_bytes_i64(53_687_091, WIRE_GRADIENT_STOP_BYTES.to_int64()),
    Some(MAX_ALIGNED_WIRE_BYTES_I64),
  )
  assert_eq(try_add_wire_bytes_i64(40L, MAX_ALIGNED_WIRE_BYTES_I64), None)
  assert_eq(
    try_mul_wire_bytes_i64(53_687_092, WIRE_GRADIENT_STOP_BYTES.to_int64()),
    None,
  )
  assert_eq(try_mul_wire_bytes_i64(-2, 40L), None)
  assert_eq(try_mul_wire_bytes_i64(10, -8L), None)

  // Multi-record accumulation loop across Int32 boundary without 32-bit wraparound.
  let mut acc = checked_damage_section_bytes_i64(0)
  let chunk = 0x2000_0000L // 512 MiB
  acc = checked_add_wire_bytes_i64(acc, chunk)
  acc = checked_add_wire_bytes_i64(acc, chunk)
  acc = checked_add_wire_bytes_i64(acc, chunk)
  assert_eq(acc, 24L + 3L * chunk)
  assert_eq(try_add_wire_bytes_i64(acc, chunk), None)

  // Real DisplayFrame length matches encoded bytes length.
  let frame = DisplayFrame::from_parts(
    [@math.Rect::new(0.0, 0.0, 100.0, 100.0)],
    [
      RenderOp::push_transform(@math.Transform2D::identity()),
      RenderOp::draw_rect_fill(
        @math.Rect::new(1.0, 2.0, 3.0, 4.0),
        @primitive.Paint::solid(@math.Color::black()),
      ),
      RenderOp::pop_transform(),
    ],
  )
  let total_i64 = checked_frame_byte_length_i64(frame)
  assert_eq(total_i64, 24L + 32L + 56L + 80L + 8L)
  let enc = WireEncoder::new()
  assert_eq(enc.encode_view(frame).length().to_int64(), total_i64)
}

///|
test "whitebox: WireEncoder FixedArray growth, zero-copy view sharing, and snapshot isolation" {
  // Negative and zero initial capacity clamp to 0 and grow cleanly on first encode_view.
  let enc_neg = WireEncoder::new(capacity=-64)
  assert_eq(enc_neg.buf.length(), 0)
  assert_eq(enc_neg.last_byte_length(), 0)

  let empty = DisplayFrame::empty()
  let small = DisplayFrame::from_parts(
    [@math.Rect::new(1.0, 2.0, 3.0, 4.0)],
    [
      RenderOp::draw_rect_fill(
        @math.Rect::new(1.0, 2.0, 3.0, 4.0),
        @primitive.Paint::solid(@math.Color::white()),
      ),
    ],
  )
  let big_ops : Array[RenderOp] = []
  for i = 0; i < 20; i = i + 1 {
    big_ops.push(
      RenderOp::draw_rect_fill(
        @math.Rect::new(i.to_double() * 4.0, 0.0, 4.0, 4.0),
        @primitive.Paint::solid(@math.Color::black()),
      ),
    )
  }
  let big = DisplayFrame::from_parts(
    [@math.Rect::new(0.0, 0.0, 200.0, 20.0)],
    big_ops,
  )

  let v_empty = enc_neg.encode_view(empty)
  assert_eq(v_empty.length(), WIRE_HEADER_BYTES)
  assert_eq(enc_neg.last_byte_length(), WIRE_HEADER_BYTES)
  assert_eq(enc_neg.buf.length(), DEFAULT_WIRE_CAPACITY)

  // Grow beyond initial 256 bytes for big frame.
  let v_big = enc_neg.encode_view(big)
  let cap_after_big = enc_neg.buf.length()
  assert_true(cap_after_big >= v_big.length())
  assert_true(cap_after_big > DEFAULT_WIRE_CAPACITY)
  let snap_big = Bytes::from_array(v_big)
  assert_eq(decode_frame(snap_big), Ok(big))

  // Capture independent Bytes snapshot via encode(big), then overwrite buffer with small frame.
  let encoded_big_snap = enc_neg.encode(big)
  assert_eq(encoded_big_snap, snap_big)

  // Re-encoding a smaller frame reuses the exact same backing buffer (no realloc).
  let v_small = enc_neg.encode_view(small)
  assert_eq(enc_neg.buf.length(), cap_after_big)
  assert_eq(enc_neg.last_byte_length(), v_small.length())
  assert_true(v_small.length() < snap_big.length())
  // Zero-copy proof: earlier v_big view shares the backing buffer whose header byte_length
  // (offset 16..20) was overwritten in place by v_small, whereas encoded_big_snap is untouched.
  assert_eq(v_big[16], v_small[16])
  assert_eq(v_big[17], v_small[17])
  assert_eq(decode_frame(encoded_big_snap), Ok(big))
  assert_eq(decode_frame(Bytes::from_array(v_small)), Ok(small))

  // reset() clears length without shrinking backing capacity.
  enc_neg.reset()
  assert_eq(enc_neg.last_byte_length(), 0)
  assert_eq(enc_neg.buf.length(), cap_after_big)
}
