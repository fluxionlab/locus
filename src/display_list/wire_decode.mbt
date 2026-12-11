///|
priv struct WireReader {
  bytes : Bytes
  mut pos : Int32
  mut limit : Int32
}

///|
fn WireReader::new(bytes : Bytes) -> WireReader {
  { bytes, pos: 0, limit: bytes.length(), }
}

///|
fn WireReader::remaining(self : WireReader) -> Int32 {
  self.limit - self.pos
}

///|
fn WireReader::ensure(
  self : WireReader,
  need : Int32,
) -> Result[Unit, WireError] {
  if need < 0 || self.pos.to_int64() + need.to_int64() > self.limit.to_int64() {
    Err(WireError::TruncatedPayload(offset=self.pos))
  } else {
    Ok(())
  }
}

///|
fn read_u32_le_at(bytes : Bytes, offset : Int32) -> UInt32 {
  let b0 = bytes[offset].to_uint()
  let b1 = bytes[offset + 1].to_uint()
  let b2 = bytes[offset + 2].to_uint()
  let b3 = bytes[offset + 3].to_uint()
  b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
}

///|
fn read_u64_le_at(bytes : Bytes, offset : Int32) -> UInt64 {
  let lo = read_u32_le_at(bytes, offset).to_uint64()
  let hi = read_u32_le_at(bytes, offset + 4).to_uint64()
  lo | (hi << 32)
}

///|
fn WireReader::read_u32_le(self : WireReader) -> Result[UInt32, WireError] {
  match self.ensure(4) {
    Err(e) => Err(e)
    Ok(_) => {
      let v = read_u32_le_at(self.bytes, self.pos)
      self.pos = self.pos + 4
      Ok(v)
    }
  }
}

///|
fn WireReader::read_i32_le(self : WireReader) -> Result[Int32, WireError] {
  match self.read_u32_le() {
    Err(e) => Err(e)
    Ok(v) => Ok(v.reinterpret_as_int())
  }
}

///|
fn WireReader::read_finite_double_le(
  self : WireReader,
) -> Result[Double, WireError] {
  let off = self.pos
  match self.ensure(8) {
    Err(e) => Err(e)
    Ok(_) => {
      let v = read_u64_le_at(self.bytes, off).reinterpret_as_double()
      self.pos = off + 8
      if v.is_nan() || v.is_inf() {
        Err(WireError::NonFiniteFloat(offset=off))
      } else {
        Ok(v)
      }
    }
  }
}

///|
fn WireReader::read_zero_pad(self : WireReader) -> Result[Unit, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(v) =>
      if v == 0 {
        Ok(())
      } else {
        Err(WireError::NonZeroPadding(offset=off))
      }
  }
}

///|
fn WireReader::read_bool_i32(self : WireReader) -> Result[Bool, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(0) => Ok(false)
    Ok(1) => Ok(true)
    Ok(tag) => Err(WireError::InvalidEnumTag(offset=off, tag~))
  }
}

///|
fn WireReader::read_blend_mode(
  self : WireReader,
) -> Result[@primitive.BlendMode, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(0) => Ok(@primitive.BlendMode::Normal)
    Ok(1) => Ok(@primitive.BlendMode::Multiply)
    Ok(2) => Ok(@primitive.BlendMode::Screen)
    Ok(3) => Ok(@primitive.BlendMode::Overlay)
    Ok(4) => Ok(@primitive.BlendMode::Darken)
    Ok(5) => Ok(@primitive.BlendMode::Lighten)
    Ok(6) => Ok(@primitive.BlendMode::PlusLighter)
    Ok(7) => Ok(@primitive.BlendMode::SrcIn)
    Ok(8) => Ok(@primitive.BlendMode::DstIn)
    Ok(9) => Ok(@primitive.BlendMode::Clear)
    Ok(tag) => Err(WireError::InvalidEnumTag(offset=off, tag~))
  }
}

///|
fn WireReader::read_stroke_cap(
  self : WireReader,
) -> Result[@primitive.StrokeCap, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(0) => Ok(@primitive.StrokeCap::Butt)
    Ok(1) => Ok(@primitive.StrokeCap::Round)
    Ok(2) => Ok(@primitive.StrokeCap::Square)
    Ok(tag) => Err(WireError::InvalidEnumTag(offset=off, tag~))
  }
}

///|
fn WireReader::read_stroke_join(
  self : WireReader,
) -> Result[@primitive.StrokeJoin, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(0) => Ok(@primitive.StrokeJoin::Miter)
    Ok(1) => Ok(@primitive.StrokeJoin::Round)
    Ok(2) => Ok(@primitive.StrokeJoin::Bevel)
    Ok(tag) => Err(WireError::InvalidEnumTag(offset=off, tag~))
  }
}

///|
fn WireReader::read_stroke_alignment(
  self : WireReader,
) -> Result[@primitive.StrokeAlignment, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(0) => Ok(@primitive.StrokeAlignment::Center)
    Ok(1) => Ok(@primitive.StrokeAlignment::Inside)
    Ok(2) => Ok(@primitive.StrokeAlignment::Outside)
    Ok(tag) => Err(WireError::InvalidEnumTag(offset=off, tag~))
  }
}

///|
fn WireReader::read_fill_rule(
  self : WireReader,
) -> Result[@primitive.FillRule, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(0) => Ok(@primitive.FillRule::NonZero)
    Ok(1) => Ok(@primitive.FillRule::EvenOdd)
    Ok(tag) => Err(WireError::InvalidEnumTag(offset=off, tag~))
  }
}

///|
fn WireReader::read_text_decoration(
  self : WireReader,
) -> Result[@primitive.TextDecoration, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(0) => Ok(@primitive.TextDecoration::None)
    Ok(1) => Ok(@primitive.TextDecoration::Underline)
    Ok(2) => Ok(@primitive.TextDecoration::LineThrough)
    Ok(3) => Ok(@primitive.TextDecoration::Overline)
    Ok(tag) => Err(WireError::InvalidEnumTag(offset=off, tag~))
  }
}

///|
fn WireReader::read_image_fit(
  self : WireReader,
) -> Result[@primitive.ImageFit, WireError] {
  let off = self.pos
  match self.read_i32_le() {
    Err(e) => Err(e)
    Ok(0) => Ok(@primitive.ImageFit::Fill)
    Ok(1) => Ok(@primitive.ImageFit::Contain)
    Ok(2) => Ok(@primitive.ImageFit::Cover)
    Ok(3) => Ok(@primitive.ImageFit::ScaleDown)
    Ok(4) => Ok(@primitive.ImageFit::None)
    Ok(tag) => Err(WireError::InvalidEnumTag(offset=off, tag~))
  }
}

///|
fn WireReader::read_vec2(self : WireReader) -> Result[@math.Vec2, WireError] {
  let x = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let y = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  Ok(@math.Vec2::new(x, y))
}

///|
fn WireReader::read_rect(
  self : WireReader,
  require_non_empty~ : Bool,
) -> Result[@math.Rect, WireError] {
  let off = self.pos
  let x = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let y = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let width = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let height = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if width < 0.0 || height < 0.0 {
    return Err(WireError::InvalidValue(offset=off))
  }
  if !(x + width).is_finite() || !(y + height).is_finite() {
    return Err(WireError::InvalidValue(offset=off))
  }
  if require_non_empty {
    if width <= 0.0 || height <= 0.0 {
      return Err(WireError::InvalidValue(offset=off))
    }
    Ok(@math.Rect::new(x, y, width, height))
  } else if width == 0.0 || height == 0.0 {
    if x != 0.0 || y != 0.0 || width != 0.0 || height != 0.0 {
      return Err(WireError::InvalidValue(offset=off))
    }
    Ok(@math.Rect::empty())
  } else {
    Ok(@math.Rect::new(x, y, width, height))
  }
}

///|
fn WireReader::read_corner_vec2(
  self : WireReader,
) -> Result[@math.Vec2, WireError] {
  let off = self.pos
  let rx = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let ry = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if rx < 0.0 || ry < 0.0 || (rx == 0.0) != (ry == 0.0) {
    return Err(WireError::InvalidValue(offset=off))
  }
  Ok(@math.Vec2::new(rx, ry))
}

///|
fn WireReader::read_corner_radii(
  self : WireReader,
) -> Result[@math.CornerRadii, WireError] {
  let tl = match self.read_corner_vec2() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let tr = match self.read_corner_vec2() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let br = match self.read_corner_vec2() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let bl = match self.read_corner_vec2() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  Ok(@math.CornerRadii::from_elliptical(tl, tr, br, bl))
}

///|
fn WireReader::read_rounded_rect(
  self : WireReader,
) -> Result[@math.RoundedRect, WireError] {
  let off = self.pos
  let rect = match self.read_rect(require_non_empty=false) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let radii = match self.read_corner_radii() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if rect.is_empty() && !radii.is_zero() {
    return Err(WireError::InvalidValue(offset=off))
  }
  Ok(@math.RoundedRect::new(rect, radii))
}

///|
fn WireReader::read_transform(
  self : WireReader,
) -> Result[@math.Transform2D, WireError] {
  let a = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let b = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let c = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let d = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let e = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let f = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  Ok(@math.Transform2D::from_components(a, b, c, d, e, f))
}

///|
fn WireReader::read_color(self : WireReader) -> Result[@math.Color, WireError] {
  let off = self.pos
  let r = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let g = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let b = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let a = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if r < 0.0 ||
    r > 1.0 ||
    g < 0.0 ||
    g > 1.0 ||
    b < 0.0 ||
    b > 1.0 ||
    a < 0.0 ||
    a > 1.0 {
    return Err(WireError::InvalidValue(offset=off))
  }
  Ok(@math.Color::from_rgba(r, g, b, a))
}

///|
fn WireReader::read_gradient_stops(
  self : WireReader,
  count : Int32,
) -> Result[Array[@primitive.GradientStop], WireError] {
  if count < 0 {
    return Err(WireError::NegativeCount(count))
  }
  if count.to_int64() * WIRE_GRADIENT_STOP_BYTES.to_int64() >
    self.remaining().to_int64() {
    return Err(WireError::TruncatedPayload(offset=self.pos))
  }
  let stops : Array[@primitive.GradientStop] = []
  for i = 0; i < count; i = i + 1 {
    let off = self.pos
    let stop_offset = match self.read_finite_double_le() {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    if stop_offset < 0.0 || stop_offset > 1.0 {
      return Err(WireError::InvalidValue(offset=off))
    }
    let color = match self.read_color() {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    stops.push(@primitive.GradientStop::new(stop_offset, color))
  }
  Ok(stops)
}

///|
fn WireReader::read_paint(
  self : WireReader,
) -> Result[@primitive.Paint, WireError] {
  let tag_off = self.pos
  let kind = match self.read_i32_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let aux_off = self.pos
  let aux = match self.read_i32_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  match kind {
    0 =>
      if aux != 0 {
        Err(WireError::NonZeroPadding(offset=aux_off))
      } else {
        Ok(@primitive.Paint::None)
      }
    1 =>
      if aux != 0 {
        Err(WireError::NonZeroPadding(offset=aux_off))
      } else {
        match self.read_color() {
          Ok(c) => Ok(@primitive.Paint::Solid(c))
          Err(e) => Err(e)
        }
      }
    2 => {
      if aux < 0 {
        return Err(WireError::NegativeCount(aux))
      }
      let start = match self.read_vec2() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let end = match self.read_vec2() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let stops = match self.read_gradient_stops(aux) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      Ok(@primitive.Paint::linear_gradient(start, end, stops))
    }
    3 => {
      if aux < 0 {
        return Err(WireError::NegativeCount(aux))
      }
      let center = match self.read_vec2() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let rad_off = self.pos
      let radius = match self.read_finite_double_le() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      if radius < 0.0 {
        return Err(WireError::InvalidValue(offset=rad_off))
      }
      let stops = match self.read_gradient_stops(aux) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      Ok(@primitive.Paint::radial_gradient(center, radius, stops))
    }
    _ => Err(WireError::InvalidEnumTag(offset=tag_off, tag=kind))
  }
}

///|
fn WireReader::read_stroke(
  self : WireReader,
) -> Result[@primitive.StrokeStyle, WireError] {
  let w_off = self.pos
  let width = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if width < 0.0 {
    return Err(WireError::InvalidValue(offset=w_off))
  }
  let m_off = self.pos
  let miter_limit = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if miter_limit < 1.0 {
    return Err(WireError::InvalidValue(offset=m_off))
  }
  let cap = match self.read_stroke_cap() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let join = match self.read_stroke_join() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let alignment = match self.read_stroke_alignment() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  match self.read_zero_pad() {
    Ok(_) => ()
    Err(e) => return Err(e)
  }
  let paint = match self.read_paint() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  Ok(
    @primitive.StrokeStyle::new(
      width,
      paint,
      cap~,
      join~,
      miter_limit~,
      alignment~,
    ),
  )
}

///|
fn WireReader::read_box_shadow(
  self : WireReader,
) -> Result[@primitive.BoxShadow, WireError] {
  let offset = match self.read_vec2() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let blur_off = self.pos
  let blur_radius = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if blur_radius < 0.0 {
    return Err(WireError::InvalidValue(offset=blur_off))
  }
  let spread_radius = match self.read_finite_double_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let color = match self.read_color() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let inset = match self.read_bool_i32() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  match self.read_zero_pad() {
    Ok(_) => ()
    Err(e) => return Err(e)
  }
  Ok(
    @primitive.BoxShadow::new(offset, blur_radius, spread_radius, color, inset~),
  )
}

///|
fn WireReader::read_vector_path(
  self : WireReader,
) -> Result[@primitive.VectorPath, WireError] {
  let fill_rule = match self.read_fill_rule() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  let cmd_count = match self.read_i32_le() {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  if cmd_count < 0 {
    return Err(WireError::NegativeCount(cmd_count))
  }
  if cmd_count.to_int64() * WIRE_RECORD_HEADER_BYTES.to_int64() >
    self.remaining().to_int64() {
    return Err(WireError::TruncatedPayload(offset=self.pos))
  }
  let cmds : Array[@primitive.PathCommand] = []
  for i = 0; i < cmd_count; i = i + 1 {
    let tag_off = self.pos
    let cmd_tag = match self.read_i32_le() {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    match self.read_zero_pad() {
      Ok(_) => ()
      Err(e) => return Err(e)
    }
    match cmd_tag {
      0 => {
        let p = match self.read_vec2() {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        cmds.push(@primitive.PathCommand::MoveTo(p))
      }
      1 => {
        let p = match self.read_vec2() {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        cmds.push(@primitive.PathCommand::LineTo(p))
      }
      2 => {
        let ctrl = match self.read_vec2() {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        let to = match self.read_vec2() {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        cmds.push(@primitive.PathCommand::QuadTo(ctrl, to))
      }
      3 => {
        let c1 = match self.read_vec2() {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        let c2 = match self.read_vec2() {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        let to = match self.read_vec2() {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        cmds.push(@primitive.PathCommand::CubicTo(c1, c2, to))
      }
      4 => cmds.push(@primitive.PathCommand::Close)
      _ => return Err(WireError::InvalidEnumTag(offset=tag_off, tag=cmd_tag))
    }
  }
  Ok(@primitive.VectorPath::new(cmds, fill_rule~))
}

///|
fn parse_header(bytes : Bytes) -> Result[WireHeader, WireError] {
  let actual_len = bytes.length()
  if actual_len < WIRE_HEADER_BYTES {
    return Err(WireError::TruncatedHeader)
  }
  let magic = read_u32_le_at(bytes, 0)
  if magic != WIRE_MAGIC {
    return Err(WireError::InvalidMagic(magic))
  }
  let version = read_u32_le_at(bytes, 4).reinterpret_as_int()
  if version != WIRE_VERSION {
    return Err(WireError::UnsupportedVersion(version))
  }
  let damage_count = read_u32_le_at(bytes, 8).reinterpret_as_int()
  if damage_count < 0 {
    return Err(WireError::NegativeCount(damage_count))
  }
  let command_count = read_u32_le_at(bytes, 12).reinterpret_as_int()
  if command_count < 0 {
    return Err(WireError::NegativeCount(command_count))
  }
  let byte_length = read_u32_le_at(bytes, 16).reinterpret_as_int()
  let flags = read_u32_le_at(bytes, 20).reinterpret_as_int()
  if flags != 0 && flags != WIRE_FLAG_PIXEL_SNAPPED {
    return Err(WireError::InvalidFlags(flags))
  }
  if byte_length % WIRE_ALIGNMENT != 0 {
    return Err(WireError::UnalignedLength(byte_length))
  }
  if byte_length < WIRE_HEADER_BYTES || byte_length != actual_len {
    return Err(
      WireError::LengthMismatch(expected=byte_length, actual=actual_len),
    )
  }
  if actual_len % WIRE_ALIGNMENT != 0 {
    return Err(WireError::UnalignedLength(actual_len))
  }
  Ok({ magic, version, damage_count, command_count, byte_length, flags, })
}

///|
fn check_fixed_record_len(
  rec_start : Int32,
  expected : Int32,
  actual : Int32,
) -> Result[Unit, WireError] {
  if actual != expected {
    Err(WireError::RecordLengthMismatch(offset=rec_start, expected~, actual~))
  } else {
    Ok(())
  }
}

///|
fn WireReader::read_op_record(
  self : WireReader,
  total_len : Int32,
) -> Result[RenderOp, WireError] {
  let rec_start = self.pos
  if rec_start % WIRE_ALIGNMENT != 0 {
    return Err(WireError::UnalignedRecord(offset=rec_start, record_bytes=0))
  }
  if rec_start.to_int64() + WIRE_RECORD_HEADER_BYTES.to_int64() >
    total_len.to_int64() {
    return Err(WireError::TruncatedPayload(offset=rec_start))
  }
  let opcode = read_u32_le_at(self.bytes, rec_start).reinterpret_as_int()
  let record_bytes = read_u32_le_at(self.bytes, rec_start + 4).reinterpret_as_int()
  if opcode < OP_MIN || opcode > OP_MAX {
    return Err(WireError::UnknownOpcode(offset=rec_start, opcode~))
  }
  if record_bytes < WIRE_RECORD_HEADER_BYTES ||
    record_bytes % WIRE_ALIGNMENT != 0 {
    return Err(WireError::UnalignedRecord(offset=rec_start, record_bytes~))
  }
  let rec_end_i64 = rec_start.to_int64() + record_bytes.to_int64()
  if rec_end_i64 > total_len.to_int64() {
    return Err(WireError::TruncatedPayload(offset=rec_start))
  }
  let rec_end = rec_start + record_bytes
  self.pos = rec_start + WIRE_RECORD_HEADER_BYTES
  self.limit = rec_end

  let op : RenderOp = match opcode {
    OP_PUSH_TRANSFORM => {
      match check_fixed_record_len(rec_start, 56, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      let t = match self.read_transform() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::push_transform(t)
    }
    OP_POP_TRANSFORM => {
      match check_fixed_record_len(rec_start, 8, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      RenderOp::pop_transform()
    }
    OP_PUSH_CLIP_RECT => {
      match check_fixed_record_len(rec_start, 40, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      let r = match self.read_rect(require_non_empty=false) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::push_clip_rect(r)
    }
    OP_PUSH_CLIP_ROUNDED_RECT => {
      match check_fixed_record_len(rec_start, 104, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      let rr = match self.read_rounded_rect() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::push_clip_rounded_rect(rr)
    }
    OP_PUSH_CLIP_PATH => {
      let path = match self.read_vector_path() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::push_clip_path(path)
    }
    OP_POP_CLIP => {
      match check_fixed_record_len(rec_start, 8, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      RenderOp::pop_clip()
    }
    OP_PUSH_OPACITY_LAYER => {
      match check_fixed_record_len(rec_start, 56, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      let op_off = self.pos
      let opacity = match self.read_finite_double_le() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      if opacity < 0.0 || opacity > 1.0 {
        return Err(WireError::InvalidValue(offset=op_off))
      }
      let bounds = match self.read_rect(require_non_empty=false) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let blend_mode = match self.read_blend_mode() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match self.read_zero_pad() {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      RenderOp::push_opacity_layer(opacity, bounds, blend_mode~)
    }
    OP_POP_OPACITY_LAYER => {
      match check_fixed_record_len(rec_start, 8, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      RenderOp::pop_opacity_layer()
    }
    OP_DRAW_RECT_FILL => {
      let r = match self.read_rect(require_non_empty=false) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let paint = match self.read_paint() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::draw_rect_fill(r, paint)
    }
    OP_DRAW_RECT_STROKE => {
      let r = match self.read_rect(require_non_empty=false) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let stroke = match self.read_stroke() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::draw_rect_stroke(r, stroke)
    }
    OP_DRAW_ROUNDED_RECT_FILL => {
      let rr = match self.read_rounded_rect() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let paint = match self.read_paint() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::draw_rounded_rect_fill(rr, paint)
    }
    OP_DRAW_ROUNDED_RECT_STROKE => {
      let rr = match self.read_rounded_rect() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let stroke = match self.read_stroke() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::draw_rounded_rect_stroke(rr, stroke)
    }
    OP_DRAW_BOX_SHADOW => {
      match check_fixed_record_len(rec_start, 176, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      let rr = match self.read_rounded_rect() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let shadow = match self.read_box_shadow() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::draw_box_shadow(rr, shadow)
    }
    OP_DRAW_PATH_FILL => {
      let path = match self.read_vector_path() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let paint = match self.read_paint() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::draw_path_fill(path, paint)
    }
    OP_DRAW_PATH_STROKE => {
      let path = match self.read_vector_path() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let stroke = match self.read_stroke() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::draw_path_stroke(path, stroke)
    }
    OP_DRAW_TEXT_RUN => {
      match check_fixed_record_len(rec_start, 136, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      let raw_off = self.pos
      let raw = match self.read_i32_le() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      if raw < 0 {
        return Err(WireError::InvalidValue(offset=raw_off))
      }
      let has_baseline = match self.read_bool_i32() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let baseline_val = match self.read_finite_double_le() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let baseline = if has_baseline { Some(baseline_val) } else { None }
      let bounds = match self.read_rect(require_non_empty=false) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let color = match self.read_color() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let decoration = match self.read_text_decoration() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let has_deco_color = match self.read_bool_i32() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let deco_color_val = match self.read_color() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let decoration_color = if has_deco_color {
        Some(deco_color_val)
      } else {
        None
      }
      let thick_off = self.pos
      let decoration_thickness = match self.read_finite_double_le() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      if decoration_thickness < 0.0 {
        return Err(WireError::InvalidValue(offset=thick_off))
      }
      let style = @primitive.TextRunVisual::new(
        color,
        decoration~,
        decoration_color~,
        decoration_thickness~,
      )
      RenderOp::draw_text_run(
        @primitive.ShapedTextId::from_raw(raw),
        bounds,
        style,
        baseline~,
      )
    }
    OP_DRAW_IMAGE => {
      match check_fixed_record_len(rec_start, 152, record_bytes) {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      let raw_off = self.pos
      let raw = match self.read_i32_le() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      if raw < 0 {
        return Err(WireError::InvalidValue(offset=raw_off))
      }
      let fit = match self.read_image_fit() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let has_source = match self.read_bool_i32() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      match self.read_zero_pad() {
        Ok(_) => ()
        Err(e) => return Err(e)
      }
      let dest_rect = match self.read_rect(require_non_empty=false) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let source_val = match self.read_rect(require_non_empty=false) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let source_rect = if has_source { Some(source_val) } else { None }
      let radii = match self.read_corner_radii() {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      RenderOp::draw_image(
        @primitive.ImageId::from_raw(raw),
        dest_rect,
        source_rect~,
        fit~,
        radii~,
      )
    }
    _ => return Err(WireError::UnknownOpcode(offset=rec_start, opcode~))
  }

  let consumed = self.pos - rec_start
  if consumed != record_bytes {
    return Err(
      WireError::RecordLengthMismatch(
        offset=rec_start,
        expected=consumed,
        actual=record_bytes,
      ),
    )
  }
  self.limit = total_len
  Ok(op)
}

///|
/// Decodes an 8-byte naturally aligned little-endian binary wire frame into a
/// validated `DisplayFrame`.
///
/// Defensively rejects truncated headers/payloads, invalid magic/version/flags,
/// unaligned frame or record lengths, negative counts, non-zero padding bytes,
/// unknown opcodes or enum tags, non-finite floats, out-of-range values,
/// trailing bytes, and unbalanced state-stack streams without panicking.
pub fn decode_frame(bytes : Bytes) -> Result[DisplayFrame, WireError] {
  let header = match parse_header(bytes) {
    Ok(h) => h
    Err(e) => return Err(e)
  }
  let total_len = header.byte_length
  let damage_bytes_i64 = header.damage_count.to_int64() *
    WIRE_RECT_BYTES.to_int64()
  let ops_start_i64 = WIRE_HEADER_BYTES.to_int64() + damage_bytes_i64
  if ops_start_i64 > total_len.to_int64() {
    return Err(WireError::TruncatedPayload(offset=WIRE_HEADER_BYTES))
  }
  let ops_start = WIRE_HEADER_BYTES + header.damage_count * WIRE_RECT_BYTES
  let min_ops_bytes_i64 = header.command_count.to_int64() *
    WIRE_RECORD_HEADER_BYTES.to_int64()
  if ops_start_i64 + min_ops_bytes_i64 > total_len.to_int64() {
    return Err(WireError::TruncatedPayload(offset=ops_start))
  }

  let reader = WireReader::new(bytes)
  reader.pos = WIRE_HEADER_BYTES
  reader.limit = total_len

  let damage_rects : Array[@math.Rect] = []
  for i = 0; i < header.damage_count; i = i + 1 {
    let r = match reader.read_rect(require_non_empty=true) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    damage_rects.push(r)
  }

  let ops : Array[RenderOp] = []
  for i = 0; i < header.command_count; i = i + 1 {
    let op = match reader.read_op_record(total_len) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
    ops.push(op)
  }

  if reader.pos != total_len {
    return Err(WireError::TrailingBytes(offset=reader.pos))
  }

  match validate_stack_balance(ops) {
    Ok(_) =>
      Ok(
        DisplayFrame::from_parts(
          damage_rects,
          ops,
          pixel_snapped=header.is_pixel_snapped(),
        ),
      )
    Err(stack_err) => Err(WireError::UnbalancedStack(stack_err))
  }
}

///|
/// Inspects the 24-byte frame header and every command record span in `bytes`
/// without decoding full primitive payloads.
///
/// Validates header integrity, damage-section bounds, opcode range (`1..=17`),
/// 8-byte natural alignment of every record offset and `record_bytes`, and
/// absence of trailing bytes.
pub fn inspect_wire_layout(
  bytes : Bytes,
) -> Result[(WireHeader, Array[WireRecordSpan]), WireError] {
  let header = match parse_header(bytes) {
    Ok(h) => h
    Err(e) => return Err(e)
  }
  let total_len = header.byte_length
  let damage_bytes_i64 = header.damage_count.to_int64() *
    WIRE_RECT_BYTES.to_int64()
  let ops_start_i64 = WIRE_HEADER_BYTES.to_int64() + damage_bytes_i64
  if ops_start_i64 > total_len.to_int64() {
    return Err(WireError::TruncatedPayload(offset=WIRE_HEADER_BYTES))
  }
  let ops_start = WIRE_HEADER_BYTES + header.damage_count * WIRE_RECT_BYTES
  let min_ops_bytes_i64 = header.command_count.to_int64() *
    WIRE_RECORD_HEADER_BYTES.to_int64()
  if ops_start_i64 + min_ops_bytes_i64 > total_len.to_int64() {
    return Err(WireError::TruncatedPayload(offset=ops_start))
  }

  let spans : Array[WireRecordSpan] = []
  let mut cursor = ops_start
  for i = 0; i < header.command_count; i = i + 1 {
    if cursor % WIRE_ALIGNMENT != 0 {
      return Err(WireError::UnalignedRecord(offset=cursor, record_bytes=0))
    }
    if cursor.to_int64() + WIRE_RECORD_HEADER_BYTES.to_int64() >
      total_len.to_int64() {
      return Err(WireError::TruncatedPayload(offset=cursor))
    }
    let opcode = read_u32_le_at(bytes, cursor).reinterpret_as_int()
    let record_bytes = read_u32_le_at(bytes, cursor + 4).reinterpret_as_int()
    if opcode < OP_MIN || opcode > OP_MAX {
      return Err(WireError::UnknownOpcode(offset=cursor, opcode~))
    }
    if record_bytes < WIRE_RECORD_HEADER_BYTES ||
      record_bytes % WIRE_ALIGNMENT != 0 {
      return Err(WireError::UnalignedRecord(offset=cursor, record_bytes~))
    }
    if cursor.to_int64() + record_bytes.to_int64() > total_len.to_int64() {
      return Err(WireError::TruncatedPayload(offset=cursor))
    }
    spans.push({ opcode, byte_offset: cursor, record_bytes, })
    cursor = cursor + record_bytes
  }
  if cursor != total_len {
    return Err(WireError::TrailingBytes(offset=cursor))
  }
  Ok((header, spans))
}
