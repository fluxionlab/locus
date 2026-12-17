///|
const DEFAULT_WIRE_CAPACITY : Int32 = 256

///|
/// Largest 8-byte naturally aligned positive `Int32` byte length
/// (`2_147_483_640` = `0x7FFF_FFF8`).
const MAX_ALIGNED_WIRE_BYTES_I64 : Int64 = 0x7FFF_FFF8L

///|
fn try_add_wire_bytes_i64(acc : Int64, delta : Int64) -> Int64? {
  if acc < 0L ||
    delta < 0L ||
    acc > MAX_ALIGNED_WIRE_BYTES_I64 ||
    delta > MAX_ALIGNED_WIRE_BYTES_I64 - acc {
    None
  } else {
    Some(acc + delta)
  }
}

///|
fn checked_add_wire_bytes_i64(acc : Int64, delta : Int64) -> Int64 {
  match try_add_wire_bytes_i64(acc, delta) {
    Some(v) => v
    None =>
      abort(
        "WireEncoder byte length overflow: total exceeds MAX_ALIGNED_WIRE_BYTES_I64",
      )
  }
}

///|
fn try_mul_wire_bytes_i64(count : Int32, elem_bytes : Int64) -> Int64? {
  if count < 0 || elem_bytes < 0L {
    return None
  }
  let count_i64 = count.to_int64()
  if elem_bytes > 0L && count_i64 > MAX_ALIGNED_WIRE_BYTES_I64 / elem_bytes {
    None
  } else {
    Some(count_i64 * elem_bytes)
  }
}

///|
fn checked_mul_wire_bytes_i64(count : Int32, elem_bytes : Int64) -> Int64 {
  match try_mul_wire_bytes_i64(count, elem_bytes) {
    Some(v) => v
    None =>
      abort(
        "WireEncoder byte length overflow: count * elem_bytes exceeds MAX_ALIGNED_WIRE_BYTES_I64",
      )
  }
}

///|
fn try_damage_section_bytes_i64(damage_count : Int32) -> Int64? {
  let damage_bytes = match
    try_mul_wire_bytes_i64(damage_count, WIRE_RECT_BYTES.to_int64()) {
    Some(v) => v
    None => return None
  }
  try_add_wire_bytes_i64(WIRE_HEADER_BYTES.to_int64(), damage_bytes)
}

///|
fn checked_damage_section_bytes_i64(damage_count : Int32) -> Int64 {
  match try_damage_section_bytes_i64(damage_count) {
    Some(v) => v
    None =>
      abort(
        "WireEncoder byte length overflow: header + damage section exceeds MAX_ALIGNED_WIRE_BYTES_I64",
      )
  }
}

///|
fn blend_mode_to_tag(mode : @primitive.BlendMode) -> Int32 {
  match mode {
    @primitive.BlendMode::Normal => 0
    @primitive.BlendMode::Multiply => 1
    @primitive.BlendMode::Screen => 2
    @primitive.BlendMode::Overlay => 3
    @primitive.BlendMode::Darken => 4
    @primitive.BlendMode::Lighten => 5
    @primitive.BlendMode::PlusLighter => 6
    @primitive.BlendMode::SrcIn => 7
    @primitive.BlendMode::DstIn => 8
    @primitive.BlendMode::Clear => 9
  }
}

///|
fn stroke_cap_to_tag(cap : @primitive.StrokeCap) -> Int32 {
  match cap {
    @primitive.StrokeCap::Butt => 0
    @primitive.StrokeCap::Round => 1
    @primitive.StrokeCap::Square => 2
  }
}

///|
fn stroke_join_to_tag(join : @primitive.StrokeJoin) -> Int32 {
  match join {
    @primitive.StrokeJoin::Miter => 0
    @primitive.StrokeJoin::Round => 1
    @primitive.StrokeJoin::Bevel => 2
  }
}

///|
fn stroke_alignment_to_tag(align : @primitive.StrokeAlignment) -> Int32 {
  match align {
    @primitive.StrokeAlignment::Center => 0
    @primitive.StrokeAlignment::Inside => 1
    @primitive.StrokeAlignment::Outside => 2
  }
}

///|
fn fill_rule_to_tag(rule : @primitive.FillRule) -> Int32 {
  match rule {
    @primitive.FillRule::NonZero => 0
    @primitive.FillRule::EvenOdd => 1
  }
}

///|
fn text_decoration_to_tag(deco : @primitive.TextDecoration) -> Int32 {
  match deco {
    @primitive.TextDecoration::None => 0
    @primitive.TextDecoration::Underline => 1
    @primitive.TextDecoration::LineThrough => 2
    @primitive.TextDecoration::Overline => 3
  }
}

///|
fn image_fit_to_tag(fit : @primitive.ImageFit) -> Int32 {
  match fit {
    @primitive.ImageFit::Fill => 0
    @primitive.ImageFit::Contain => 1
    @primitive.ImageFit::Cover => 2
    @primitive.ImageFit::ScaleDown => 3
    @primitive.ImageFit::None => 4
  }
}

///|
fn paint_wire_bytes(paint : @primitive.Paint) -> Int64 {
  match paint {
    @primitive.Paint::None => WIRE_RECORD_HEADER_BYTES.to_int64()
    @primitive.Paint::Solid(_) =>
      WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_COLOR_BYTES.to_int64()
    @primitive.Paint::LinearGradient(g) => {
      let base = WIRE_RECORD_HEADER_BYTES.to_int64() +
        WIRE_VEC2_BYTES.to_int64() * 2L
      let stops_bytes = checked_mul_wire_bytes_i64(
        g.stop_count(),
        WIRE_GRADIENT_STOP_BYTES.to_int64(),
      )
      checked_add_wire_bytes_i64(base, stops_bytes)
    }
    @primitive.Paint::RadialGradient(g) => {
      let base = WIRE_RECORD_HEADER_BYTES.to_int64() +
        WIRE_VEC2_BYTES.to_int64() +
        8L
      let stops_bytes = checked_mul_wire_bytes_i64(
        g.stop_count(),
        WIRE_GRADIENT_STOP_BYTES.to_int64(),
      )
      checked_add_wire_bytes_i64(base, stops_bytes)
    }
  }
}

///|
fn stroke_wire_bytes(stroke : @primitive.StrokeStyle) -> Int64 {
  checked_add_wire_bytes_i64(
    WIRE_STROKE_HEADER_BYTES.to_int64(),
    paint_wire_bytes(stroke.paint()),
  )
}

///|
fn path_wire_bytes(path : @primitive.VectorPath) -> Int64 {
  let cmds = path.commands()
  let mut total = WIRE_RECORD_HEADER_BYTES.to_int64()
  for i = 0; i < cmds.length(); i = i + 1 {
    let cmd_bytes : Int64 = match cmds[i] {
      @primitive.PathCommand::MoveTo(_) | @primitive.PathCommand::LineTo(_) =>
        WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_VEC2_BYTES.to_int64()
      @primitive.PathCommand::QuadTo(_, _) =>
        WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_VEC2_BYTES.to_int64() * 2L
      @primitive.PathCommand::CubicTo(_, _, _) =>
        WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_VEC2_BYTES.to_int64() * 3L
      @primitive.PathCommand::Close => WIRE_RECORD_HEADER_BYTES.to_int64()
    }
    total = checked_add_wire_bytes_i64(total, cmd_bytes)
  }
  total
}

///|
fn op_record_bytes(op : RenderOp) -> Int64 {
  match op {
    RenderOp::PushTransform(_) =>
      WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_TRANSFORM_BYTES.to_int64()
    RenderOp::PopTransform => WIRE_RECORD_HEADER_BYTES.to_int64()
    RenderOp::PushClipRect(_) =>
      WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_RECT_BYTES.to_int64()
    RenderOp::PushClipRoundedRect(_) =>
      WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_ROUNDED_RECT_BYTES.to_int64()
    RenderOp::PushClipPath(path) =>
      checked_add_wire_bytes_i64(
        WIRE_RECORD_HEADER_BYTES.to_int64(),
        path_wire_bytes(path),
      )
    RenderOp::PopClip => WIRE_RECORD_HEADER_BYTES.to_int64()
    RenderOp::PushOpacityLayer(..) =>
      WIRE_RECORD_HEADER_BYTES.to_int64() +
      8L +
      WIRE_RECT_BYTES.to_int64() +
      8L
    RenderOp::PopOpacityLayer => WIRE_RECORD_HEADER_BYTES.to_int64()
    RenderOp::DrawRectFill(_, paint) =>
      checked_add_wire_bytes_i64(
        WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_RECT_BYTES.to_int64(),
        paint_wire_bytes(paint),
      )
    RenderOp::DrawRectStroke(_, stroke) =>
      checked_add_wire_bytes_i64(
        WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_RECT_BYTES.to_int64(),
        stroke_wire_bytes(stroke),
      )
    RenderOp::DrawRoundedRectFill(_, paint) =>
      checked_add_wire_bytes_i64(
        WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_ROUNDED_RECT_BYTES.to_int64(),
        paint_wire_bytes(paint),
      )
    RenderOp::DrawRoundedRectStroke(_, stroke) =>
      checked_add_wire_bytes_i64(
        WIRE_RECORD_HEADER_BYTES.to_int64() + WIRE_ROUNDED_RECT_BYTES.to_int64(),
        stroke_wire_bytes(stroke),
      )
    RenderOp::DrawBoxShadow(_, _) =>
      WIRE_RECORD_HEADER_BYTES.to_int64() +
      WIRE_ROUNDED_RECT_BYTES.to_int64() +
      WIRE_BOX_SHADOW_BYTES.to_int64()
    RenderOp::DrawPathFill(path, paint) =>
      checked_add_wire_bytes_i64(
        checked_add_wire_bytes_i64(
          WIRE_RECORD_HEADER_BYTES.to_int64(),
          path_wire_bytes(path),
        ),
        paint_wire_bytes(paint),
      )
    RenderOp::DrawPathStroke(path, stroke) =>
      checked_add_wire_bytes_i64(
        checked_add_wire_bytes_i64(
          WIRE_RECORD_HEADER_BYTES.to_int64(),
          path_wire_bytes(path),
        ),
        stroke_wire_bytes(stroke),
      )
    RenderOp::DrawTextRun(..) =>
      WIRE_RECORD_HEADER_BYTES.to_int64() +
      8L +
      8L +
      WIRE_RECT_BYTES.to_int64() +
      WIRE_COLOR_BYTES.to_int64() +
      8L +
      WIRE_COLOR_BYTES.to_int64() +
      8L
    RenderOp::DrawImage(..) =>
      WIRE_RECORD_HEADER_BYTES.to_int64() +
      16L +
      WIRE_RECT_BYTES.to_int64() * 2L +
      WIRE_CORNER_RADII_BYTES.to_int64()
  }
}

///|
fn checked_frame_byte_length_i64(frame : DisplayFrame) -> Int64 {
  let mut total = checked_damage_section_bytes_i64(frame.damage_rects.length())
  let command_count = frame.ops.length()
  for i = 0; i < command_count; i = i + 1 {
    total = checked_add_wire_bytes_i64(total, op_record_bytes(frame.ops[i]))
  }
  total
}

///|
/// Reusable 8-byte naturally aligned little-endian binary wire encoder.
///
/// Reuses an internal contiguous `FixedArray[Byte]` buffer across frames so
/// per-frame native C-FFI submission via `encode_view` avoids both scratch
/// reallocations and `to_bytes()` copies.
pub struct WireEncoder {
  priv mut buf : FixedArray[Byte]
  priv mut len : Int32
}

///|
/// Creates a new `WireEncoder` with an optional initial scratch capacity in bytes.
pub fn WireEncoder::new(capacity~ : Int32 = 256) -> WireEncoder {
  let cap = if capacity < 0 { 0 } else { capacity }
  { buf: FixedArray::make(cap, b'\x00'), len: 0 }
}

///|
/// Clears the internal scratch buffer length while preserving allocated capacity.
pub fn WireEncoder::reset(self : WireEncoder) -> Unit {
  self.len = 0
}

///|
/// Byte length currently stored in the scratch buffer (from the last `encode` or
/// `encode_view`).
pub fn WireEncoder::last_byte_length(self : WireEncoder) -> Int32 {
  self.len
}

///|
fn WireEncoder::ensure_capacity(self : WireEncoder, required : Int32) -> Unit {
  if required <= self.buf.length() {
    return
  }
  let cur_cap = self.buf.length().to_int64()
  let req_i64 = required.to_int64()
  let mut next_cap = if cur_cap < DEFAULT_WIRE_CAPACITY.to_int64() {
    DEFAULT_WIRE_CAPACITY.to_int64()
  } else {
    cur_cap * 2L
  }
  while next_cap < req_i64 && next_cap < MAX_ALIGNED_WIRE_BYTES_I64 {
    next_cap = next_cap * 2L
  }
  if next_cap > MAX_ALIGNED_WIRE_BYTES_I64 {
    next_cap = MAX_ALIGNED_WIRE_BYTES_I64
  }
  self.buf = FixedArray::make(next_cap.to_int(), b'\x00')
}

///|
fn WireEncoder::write_u32_le(self : WireEncoder, v : UInt32) -> Unit {
  self.buf.unsafe_write_uint32_le(self.len, v)
  self.len = self.len + 4
}

///|
fn WireEncoder::write_i32_le(self : WireEncoder, v : Int32) -> Unit {
  self.buf.unsafe_write_uint32_le(self.len, v.reinterpret_as_uint())
  self.len = self.len + 4
}

///|
fn WireEncoder::write_double_le(self : WireEncoder, v : Double) -> Unit {
  self.buf.unsafe_write_uint64_le(self.len, v.reinterpret_as_uint64())
  self.len = self.len + 8
}

///|
fn WireEncoder::write_vec2(self : WireEncoder, v : @math.Vec2) -> Unit {
  self.write_double_le(v.x())
  self.write_double_le(v.y())
}

///|
fn WireEncoder::write_rect(self : WireEncoder, r : @math.Rect) -> Unit {
  self.write_double_le(r.x())
  self.write_double_le(r.y())
  self.write_double_le(r.width())
  self.write_double_le(r.height())
}

///|
fn WireEncoder::write_corner_radii(
  self : WireEncoder,
  radii : @math.CornerRadii,
) -> Unit {
  self.write_vec2(radii.top_left())
  self.write_vec2(radii.top_right())
  self.write_vec2(radii.bottom_right())
  self.write_vec2(radii.bottom_left())
}

///|
fn WireEncoder::write_rounded_rect(
  self : WireEncoder,
  rr : @math.RoundedRect,
) -> Unit {
  self.write_rect(rr.rect())
  self.write_corner_radii(rr.radii())
}

///|
fn WireEncoder::write_transform(
  self : WireEncoder,
  t : @math.Transform2D,
) -> Unit {
  self.write_double_le(t.a())
  self.write_double_le(t.b())
  self.write_double_le(t.c())
  self.write_double_le(t.d())
  self.write_double_le(t.e())
  self.write_double_le(t.f())
}

///|
fn WireEncoder::write_color(self : WireEncoder, c : @math.Color) -> Unit {
  self.write_double_le(c.r())
  self.write_double_le(c.g())
  self.write_double_le(c.b())
  self.write_double_le(c.a())
}

///|
fn WireEncoder::write_gradient_stops(
  self : WireEncoder,
  stops : Array[@primitive.GradientStop],
) -> Unit {
  for i = 0; i < stops.length(); i = i + 1 {
    let stop = stops[i]
    self.write_double_le(stop.offset())
    self.write_color(stop.color())
  }
}

///|
fn WireEncoder::write_paint(
  self : WireEncoder,
  paint : @primitive.Paint,
) -> Unit {
  match paint {
    @primitive.Paint::None => {
      self.write_i32_le(0)
      self.write_i32_le(0)
    }
    @primitive.Paint::Solid(c) => {
      self.write_i32_le(1)
      self.write_i32_le(0)
      self.write_color(c)
    }
    @primitive.Paint::LinearGradient(g) => {
      let stops = g.stops()
      self.write_i32_le(2)
      self.write_i32_le(stops.length())
      self.write_vec2(g.start())
      self.write_vec2(g.end())
      self.write_gradient_stops(stops)
    }
    @primitive.Paint::RadialGradient(g) => {
      let stops = g.stops()
      self.write_i32_le(3)
      self.write_i32_le(stops.length())
      self.write_vec2(g.center())
      self.write_double_le(g.radius())
      self.write_gradient_stops(stops)
    }
  }
}

///|
fn WireEncoder::write_stroke(
  self : WireEncoder,
  stroke : @primitive.StrokeStyle,
) -> Unit {
  self.write_double_le(stroke.width())
  self.write_double_le(stroke.miter_limit())
  self.write_i32_le(stroke_cap_to_tag(stroke.cap()))
  self.write_i32_le(stroke_join_to_tag(stroke.join()))
  self.write_i32_le(stroke_alignment_to_tag(stroke.alignment()))
  self.write_i32_le(0)
  self.write_paint(stroke.paint())
}

///|
fn WireEncoder::write_box_shadow(
  self : WireEncoder,
  shadow : @primitive.BoxShadow,
) -> Unit {
  self.write_vec2(shadow.offset())
  self.write_double_le(shadow.blur_radius())
  self.write_double_le(shadow.spread_radius())
  self.write_color(shadow.color())
  self.write_i32_le(if shadow.inset() { 1 } else { 0 })
  self.write_i32_le(0)
}

///|
fn WireEncoder::write_vector_path(
  self : WireEncoder,
  path : @primitive.VectorPath,
) -> Unit {
  let cmds = path.commands()
  self.write_i32_le(fill_rule_to_tag(path.fill_rule()))
  self.write_i32_le(cmds.length())
  for i = 0; i < cmds.length(); i = i + 1 {
    match cmds[i] {
      @primitive.PathCommand::MoveTo(p) => {
        self.write_i32_le(0)
        self.write_i32_le(0)
        self.write_vec2(p)
      }
      @primitive.PathCommand::LineTo(p) => {
        self.write_i32_le(1)
        self.write_i32_le(0)
        self.write_vec2(p)
      }
      @primitive.PathCommand::QuadTo(ctrl, to) => {
        self.write_i32_le(2)
        self.write_i32_le(0)
        self.write_vec2(ctrl)
        self.write_vec2(to)
      }
      @primitive.PathCommand::CubicTo(c1, c2, to) => {
        self.write_i32_le(3)
        self.write_i32_le(0)
        self.write_vec2(c1)
        self.write_vec2(c2)
        self.write_vec2(to)
      }
      @primitive.PathCommand::Close => {
        self.write_i32_le(4)
        self.write_i32_le(0)
      }
    }
  }
}

///|
fn WireEncoder::write_record_header(
  self : WireEncoder,
  opcode : Int32,
  record_bytes : Int32,
) -> Unit {
  self.write_i32_le(opcode)
  self.write_i32_le(record_bytes)
}

///|
fn WireEncoder::write_op(self : WireEncoder, op : RenderOp) -> Unit {
  let rec_bytes = op_record_bytes(op).to_int()
  match op {
    RenderOp::PushTransform(t) => {
      self.write_record_header(OP_PUSH_TRANSFORM, rec_bytes)
      self.write_transform(t)
    }
    RenderOp::PopTransform =>
      self.write_record_header(OP_POP_TRANSFORM, rec_bytes)
    RenderOp::PushClipRect(r) => {
      self.write_record_header(OP_PUSH_CLIP_RECT, rec_bytes)
      self.write_rect(r)
    }
    RenderOp::PushClipRoundedRect(rr) => {
      self.write_record_header(OP_PUSH_CLIP_ROUNDED_RECT, rec_bytes)
      self.write_rounded_rect(rr)
    }
    RenderOp::PushClipPath(path) => {
      self.write_record_header(OP_PUSH_CLIP_PATH, rec_bytes)
      self.write_vector_path(path)
    }
    RenderOp::PopClip => self.write_record_header(OP_POP_CLIP, rec_bytes)
    RenderOp::PushOpacityLayer(opacity~, bounds~, blend_mode~) => {
      self.write_record_header(OP_PUSH_OPACITY_LAYER, rec_bytes)
      self.write_double_le(opacity)
      self.write_rect(bounds)
      self.write_i32_le(blend_mode_to_tag(blend_mode))
      self.write_i32_le(0)
    }
    RenderOp::PopOpacityLayer =>
      self.write_record_header(OP_POP_OPACITY_LAYER, rec_bytes)
    RenderOp::DrawRectFill(r, paint) => {
      self.write_record_header(OP_DRAW_RECT_FILL, rec_bytes)
      self.write_rect(r)
      self.write_paint(paint)
    }
    RenderOp::DrawRectStroke(r, stroke) => {
      self.write_record_header(OP_DRAW_RECT_STROKE, rec_bytes)
      self.write_rect(r)
      self.write_stroke(stroke)
    }
    RenderOp::DrawRoundedRectFill(rr, paint) => {
      self.write_record_header(OP_DRAW_ROUNDED_RECT_FILL, rec_bytes)
      self.write_rounded_rect(rr)
      self.write_paint(paint)
    }
    RenderOp::DrawRoundedRectStroke(rr, stroke) => {
      self.write_record_header(OP_DRAW_ROUNDED_RECT_STROKE, rec_bytes)
      self.write_rounded_rect(rr)
      self.write_stroke(stroke)
    }
    RenderOp::DrawBoxShadow(rr, shadow) => {
      self.write_record_header(OP_DRAW_BOX_SHADOW, rec_bytes)
      self.write_rounded_rect(rr)
      self.write_box_shadow(shadow)
    }
    RenderOp::DrawPathFill(path, paint) => {
      self.write_record_header(OP_DRAW_PATH_FILL, rec_bytes)
      self.write_vector_path(path)
      self.write_paint(paint)
    }
    RenderOp::DrawPathStroke(path, stroke) => {
      self.write_record_header(OP_DRAW_PATH_STROKE, rec_bytes)
      self.write_vector_path(path)
      self.write_stroke(stroke)
    }
    RenderOp::DrawTextRun(shaped_text~, bounds~, baseline~, style~) => {
      self.write_record_header(OP_DRAW_TEXT_RUN, rec_bytes)
      self.write_i32_le(shaped_text.to_raw())
      match baseline {
        Some(bl) => {
          self.write_i32_le(1)
          self.write_double_le(bl)
        }
        None => {
          self.write_i32_le(0)
          self.write_double_le(0.0)
        }
      }
      self.write_rect(bounds)
      self.write_color(style.color())
      self.write_i32_le(text_decoration_to_tag(style.decoration()))
      match style.decoration_color() {
        Some(dc) => {
          self.write_i32_le(1)
          self.write_color(dc)
        }
        None => {
          self.write_i32_le(0)
          self.write_color(@math.Color::transparent())
        }
      }
      self.write_double_le(style.decoration_thickness())
    }
    RenderOp::DrawImage(image~, dest_rect~, source_rect~, fit~, radii~) => {
      self.write_record_header(OP_DRAW_IMAGE, rec_bytes)
      self.write_i32_le(image.to_raw())
      self.write_i32_le(image_fit_to_tag(fit))
      match source_rect {
        Some(sr) => {
          self.write_i32_le(1)
          self.write_i32_le(0)
          self.write_rect(dest_rect)
          self.write_rect(sr)
        }
        None => {
          self.write_i32_le(0)
          self.write_i32_le(0)
          self.write_rect(dest_rect)
          self.write_rect(@math.Rect::empty())
        }
      }
      self.write_corner_radii(radii)
    }
  }
}

///|
/// Encodes `frame` into the encoder's reusable contiguous byte buffer and
/// returns a zero-copy `ArrayView[Byte]` slice valid until the next
/// `encode_view`, `encode`, or `reset` call on `self`.
pub fn WireEncoder::encode_view(
  self : WireEncoder,
  frame : DisplayFrame,
) -> ArrayView[Byte] {
  let damage_count = frame.damage_rects.length()
  let command_count = frame.ops.length()
  let expected_total_i64 = checked_frame_byte_length_i64(frame)
  let expected_total = expected_total_i64.to_int()
  self.ensure_capacity(expected_total)
  self.len = 0
  let flags = if frame.pixel_snapped { WIRE_FLAG_PIXEL_SNAPPED } else { 0 }

  // 24-byte fixed little-endian frame header.
  self.write_u32_le(WIRE_MAGIC)
  self.write_i32_le(WIRE_VERSION)
  self.write_i32_le(damage_count)
  self.write_i32_le(command_count)
  self.write_i32_le(expected_total)
  self.write_i32_le(flags)

  // Damage rectangles (32 bytes each).
  for i = 0; i < damage_count; i = i + 1 {
    self.write_rect(frame.damage_rects[i])
  }

  // Naturally 8-byte aligned command records.
  for i = 0; i < command_count; i = i + 1 {
    self.write_op(frame.ops[i])
  }

  if self.len != expected_total || self.len % WIRE_ALIGNMENT != 0 {
    abort(
      "WireEncoder invariant violated: unaligned or mismatched byte length",
    )
  }
  self.buf[0:self.len]
}

///|
/// Encodes `frame` into a freshly snapshotted, 8-byte naturally aligned
/// little-endian `Bytes` payload using the encoder's reusable scratch buffer.
pub fn WireEncoder::encode(self : WireEncoder, frame : DisplayFrame) -> Bytes {
  Bytes::from_array(self.encode_view(frame))
}

///|
/// One-shot convenience wrapper encoding `frame` into 8-byte naturally aligned
/// little-endian binary wire format.
pub fn encode_frame(frame : DisplayFrame) -> Bytes {
  let encoder = WireEncoder::new()
  encoder.encode(frame)
}
