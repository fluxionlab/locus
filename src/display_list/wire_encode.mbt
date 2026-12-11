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
fn paint_wire_bytes(paint : @primitive.Paint) -> Int32 {
  match paint {
    @primitive.Paint::None => WIRE_RECORD_HEADER_BYTES
    @primitive.Paint::Solid(_) => WIRE_RECORD_HEADER_BYTES + WIRE_COLOR_BYTES
    @primitive.Paint::LinearGradient(g) =>
      WIRE_RECORD_HEADER_BYTES +
      WIRE_VEC2_BYTES * 2 +
      g.stop_count() * WIRE_GRADIENT_STOP_BYTES
    @primitive.Paint::RadialGradient(g) =>
      WIRE_RECORD_HEADER_BYTES +
      WIRE_VEC2_BYTES +
      8 +
      g.stop_count() * WIRE_GRADIENT_STOP_BYTES
  }
}

///|
fn stroke_wire_bytes(stroke : @primitive.StrokeStyle) -> Int32 {
  WIRE_STROKE_HEADER_BYTES + paint_wire_bytes(stroke.paint())
}

///|
fn path_wire_bytes(path : @primitive.VectorPath) -> Int32 {
  let cmds = path.commands()
  let mut total = WIRE_RECORD_HEADER_BYTES
  for i = 0; i < cmds.length(); i = i + 1 {
    total = total +
      (match cmds[i] {
        @primitive.PathCommand::MoveTo(_) | @primitive.PathCommand::LineTo(_) =>
          WIRE_RECORD_HEADER_BYTES + WIRE_VEC2_BYTES
        @primitive.PathCommand::QuadTo(_, _) =>
          WIRE_RECORD_HEADER_BYTES + WIRE_VEC2_BYTES * 2
        @primitive.PathCommand::CubicTo(_, _, _) =>
          WIRE_RECORD_HEADER_BYTES + WIRE_VEC2_BYTES * 3
        @primitive.PathCommand::Close => WIRE_RECORD_HEADER_BYTES
      })
  }
  total
}

///|
fn op_record_bytes(op : RenderOp) -> Int32 {
  match op {
    RenderOp::PushTransform(_) =>
      WIRE_RECORD_HEADER_BYTES + WIRE_TRANSFORM_BYTES
    RenderOp::PopTransform => WIRE_RECORD_HEADER_BYTES
    RenderOp::PushClipRect(_) => WIRE_RECORD_HEADER_BYTES + WIRE_RECT_BYTES
    RenderOp::PushClipRoundedRect(_) =>
      WIRE_RECORD_HEADER_BYTES + WIRE_ROUNDED_RECT_BYTES
    RenderOp::PushClipPath(path) =>
      WIRE_RECORD_HEADER_BYTES + path_wire_bytes(path)
    RenderOp::PopClip => WIRE_RECORD_HEADER_BYTES
    RenderOp::PushOpacityLayer(..) =>
      WIRE_RECORD_HEADER_BYTES + 8 + WIRE_RECT_BYTES + 8
    RenderOp::PopOpacityLayer => WIRE_RECORD_HEADER_BYTES
    RenderOp::DrawRectFill(_, paint) =>
      WIRE_RECORD_HEADER_BYTES + WIRE_RECT_BYTES + paint_wire_bytes(paint)
    RenderOp::DrawRectStroke(_, stroke) =>
      WIRE_RECORD_HEADER_BYTES + WIRE_RECT_BYTES + stroke_wire_bytes(stroke)
    RenderOp::DrawRoundedRectFill(_, paint) =>
      WIRE_RECORD_HEADER_BYTES +
      WIRE_ROUNDED_RECT_BYTES +
      paint_wire_bytes(paint)
    RenderOp::DrawRoundedRectStroke(_, stroke) =>
      WIRE_RECORD_HEADER_BYTES +
      WIRE_ROUNDED_RECT_BYTES +
      stroke_wire_bytes(stroke)
    RenderOp::DrawBoxShadow(_, _) =>
      WIRE_RECORD_HEADER_BYTES + WIRE_ROUNDED_RECT_BYTES + WIRE_BOX_SHADOW_BYTES
    RenderOp::DrawPathFill(path, paint) =>
      WIRE_RECORD_HEADER_BYTES + path_wire_bytes(path) + paint_wire_bytes(paint)
    RenderOp::DrawPathStroke(path, stroke) =>
      WIRE_RECORD_HEADER_BYTES +
      path_wire_bytes(path) +
      stroke_wire_bytes(stroke)
    RenderOp::DrawTextRun(..) =>
      WIRE_RECORD_HEADER_BYTES +
      8 +
      8 +
      WIRE_RECT_BYTES +
      WIRE_COLOR_BYTES +
      8 +
      WIRE_COLOR_BYTES +
      8
    RenderOp::DrawImage(..) =>
      WIRE_RECORD_HEADER_BYTES +
      16 +
      WIRE_RECT_BYTES * 2 +
      WIRE_CORNER_RADII_BYTES
  }
}

///|
fn write_vec2(buf : @buffer.Buffer, v : @math.Vec2) -> Unit {
  buf.write_double_le(v.x())
  buf.write_double_le(v.y())
}

///|
fn write_rect(buf : @buffer.Buffer, r : @math.Rect) -> Unit {
  buf.write_double_le(r.x())
  buf.write_double_le(r.y())
  buf.write_double_le(r.width())
  buf.write_double_le(r.height())
}

///|
fn write_corner_radii(buf : @buffer.Buffer, radii : @math.CornerRadii) -> Unit {
  write_vec2(buf, radii.top_left())
  write_vec2(buf, radii.top_right())
  write_vec2(buf, radii.bottom_right())
  write_vec2(buf, radii.bottom_left())
}

///|
fn write_rounded_rect(buf : @buffer.Buffer, rr : @math.RoundedRect) -> Unit {
  write_rect(buf, rr.rect())
  write_corner_radii(buf, rr.radii())
}

///|
fn write_transform(buf : @buffer.Buffer, t : @math.Transform2D) -> Unit {
  buf.write_double_le(t.a())
  buf.write_double_le(t.b())
  buf.write_double_le(t.c())
  buf.write_double_le(t.d())
  buf.write_double_le(t.e())
  buf.write_double_le(t.f())
}

///|
fn write_color(buf : @buffer.Buffer, c : @math.Color) -> Unit {
  buf.write_double_le(c.r())
  buf.write_double_le(c.g())
  buf.write_double_le(c.b())
  buf.write_double_le(c.a())
}

///|
fn write_gradient_stops(
  buf : @buffer.Buffer,
  stops : Array[@primitive.GradientStop],
) -> Unit {
  for i = 0; i < stops.length(); i = i + 1 {
    let stop = stops[i]
    buf.write_double_le(stop.offset())
    write_color(buf, stop.color())
  }
}

///|
fn write_paint(buf : @buffer.Buffer, paint : @primitive.Paint) -> Unit {
  match paint {
    @primitive.Paint::None => {
      buf.write_int_le(0)
      buf.write_int_le(0)
    }
    @primitive.Paint::Solid(c) => {
      buf.write_int_le(1)
      buf.write_int_le(0)
      write_color(buf, c)
    }
    @primitive.Paint::LinearGradient(g) => {
      let stops = g.stops()
      buf.write_int_le(2)
      buf.write_int_le(stops.length())
      write_vec2(buf, g.start())
      write_vec2(buf, g.end())
      write_gradient_stops(buf, stops)
    }
    @primitive.Paint::RadialGradient(g) => {
      let stops = g.stops()
      buf.write_int_le(3)
      buf.write_int_le(stops.length())
      write_vec2(buf, g.center())
      buf.write_double_le(g.radius())
      write_gradient_stops(buf, stops)
    }
  }
}

///|
fn write_stroke(buf : @buffer.Buffer, stroke : @primitive.StrokeStyle) -> Unit {
  buf.write_double_le(stroke.width())
  buf.write_double_le(stroke.miter_limit())
  buf.write_int_le(stroke_cap_to_tag(stroke.cap()))
  buf.write_int_le(stroke_join_to_tag(stroke.join()))
  buf.write_int_le(stroke_alignment_to_tag(stroke.alignment()))
  buf.write_int_le(0)
  write_paint(buf, stroke.paint())
}

///|
fn write_box_shadow(
  buf : @buffer.Buffer,
  shadow : @primitive.BoxShadow,
) -> Unit {
  write_vec2(buf, shadow.offset())
  buf.write_double_le(shadow.blur_radius())
  buf.write_double_le(shadow.spread_radius())
  write_color(buf, shadow.color())
  buf.write_int_le(if shadow.inset() { 1 } else { 0 })
  buf.write_int_le(0)
}

///|
fn write_vector_path(
  buf : @buffer.Buffer,
  path : @primitive.VectorPath,
) -> Unit {
  let cmds = path.commands()
  buf.write_int_le(fill_rule_to_tag(path.fill_rule()))
  buf.write_int_le(cmds.length())
  for i = 0; i < cmds.length(); i = i + 1 {
    match cmds[i] {
      @primitive.PathCommand::MoveTo(p) => {
        buf.write_int_le(0)
        buf.write_int_le(0)
        write_vec2(buf, p)
      }
      @primitive.PathCommand::LineTo(p) => {
        buf.write_int_le(1)
        buf.write_int_le(0)
        write_vec2(buf, p)
      }
      @primitive.PathCommand::QuadTo(ctrl, to) => {
        buf.write_int_le(2)
        buf.write_int_le(0)
        write_vec2(buf, ctrl)
        write_vec2(buf, to)
      }
      @primitive.PathCommand::CubicTo(c1, c2, to) => {
        buf.write_int_le(3)
        buf.write_int_le(0)
        write_vec2(buf, c1)
        write_vec2(buf, c2)
        write_vec2(buf, to)
      }
      @primitive.PathCommand::Close => {
        buf.write_int_le(4)
        buf.write_int_le(0)
      }
    }
  }
}

///|
fn write_record_header(
  buf : @buffer.Buffer,
  opcode : Int32,
  record_bytes : Int32,
) -> Unit {
  buf.write_int_le(opcode)
  buf.write_int_le(record_bytes)
}

///|
fn write_op(buf : @buffer.Buffer, op : RenderOp) -> Unit {
  let rec_bytes = op_record_bytes(op)
  match op {
    RenderOp::PushTransform(t) => {
      write_record_header(buf, OP_PUSH_TRANSFORM, rec_bytes)
      write_transform(buf, t)
    }
    RenderOp::PopTransform =>
      write_record_header(buf, OP_POP_TRANSFORM, rec_bytes)
    RenderOp::PushClipRect(r) => {
      write_record_header(buf, OP_PUSH_CLIP_RECT, rec_bytes)
      write_rect(buf, r)
    }
    RenderOp::PushClipRoundedRect(rr) => {
      write_record_header(buf, OP_PUSH_CLIP_ROUNDED_RECT, rec_bytes)
      write_rounded_rect(buf, rr)
    }
    RenderOp::PushClipPath(path) => {
      write_record_header(buf, OP_PUSH_CLIP_PATH, rec_bytes)
      write_vector_path(buf, path)
    }
    RenderOp::PopClip => write_record_header(buf, OP_POP_CLIP, rec_bytes)
    RenderOp::PushOpacityLayer(opacity~, bounds~, blend_mode~) => {
      write_record_header(buf, OP_PUSH_OPACITY_LAYER, rec_bytes)
      buf.write_double_le(opacity)
      write_rect(buf, bounds)
      buf.write_int_le(blend_mode_to_tag(blend_mode))
      buf.write_int_le(0)
    }
    RenderOp::PopOpacityLayer =>
      write_record_header(buf, OP_POP_OPACITY_LAYER, rec_bytes)
    RenderOp::DrawRectFill(r, paint) => {
      write_record_header(buf, OP_DRAW_RECT_FILL, rec_bytes)
      write_rect(buf, r)
      write_paint(buf, paint)
    }
    RenderOp::DrawRectStroke(r, stroke) => {
      write_record_header(buf, OP_DRAW_RECT_STROKE, rec_bytes)
      write_rect(buf, r)
      write_stroke(buf, stroke)
    }
    RenderOp::DrawRoundedRectFill(rr, paint) => {
      write_record_header(buf, OP_DRAW_ROUNDED_RECT_FILL, rec_bytes)
      write_rounded_rect(buf, rr)
      write_paint(buf, paint)
    }
    RenderOp::DrawRoundedRectStroke(rr, stroke) => {
      write_record_header(buf, OP_DRAW_ROUNDED_RECT_STROKE, rec_bytes)
      write_rounded_rect(buf, rr)
      write_stroke(buf, stroke)
    }
    RenderOp::DrawBoxShadow(rr, shadow) => {
      write_record_header(buf, OP_DRAW_BOX_SHADOW, rec_bytes)
      write_rounded_rect(buf, rr)
      write_box_shadow(buf, shadow)
    }
    RenderOp::DrawPathFill(path, paint) => {
      write_record_header(buf, OP_DRAW_PATH_FILL, rec_bytes)
      write_vector_path(buf, path)
      write_paint(buf, paint)
    }
    RenderOp::DrawPathStroke(path, stroke) => {
      write_record_header(buf, OP_DRAW_PATH_STROKE, rec_bytes)
      write_vector_path(buf, path)
      write_stroke(buf, stroke)
    }
    RenderOp::DrawTextRun(shaped_text~, bounds~, baseline~, style~) => {
      write_record_header(buf, OP_DRAW_TEXT_RUN, rec_bytes)
      buf.write_int_le(shaped_text.to_raw())
      match baseline {
        Some(bl) => {
          buf.write_int_le(1)
          buf.write_double_le(bl)
        }
        None => {
          buf.write_int_le(0)
          buf.write_double_le(0.0)
        }
      }
      write_rect(buf, bounds)
      write_color(buf, style.color())
      buf.write_int_le(text_decoration_to_tag(style.decoration()))
      match style.decoration_color() {
        Some(dc) => {
          buf.write_int_le(1)
          write_color(buf, dc)
        }
        None => {
          buf.write_int_le(0)
          write_color(buf, @math.Color::transparent())
        }
      }
      buf.write_double_le(style.decoration_thickness())
    }
    RenderOp::DrawImage(image~, dest_rect~, source_rect~, fit~, radii~) => {
      write_record_header(buf, OP_DRAW_IMAGE, rec_bytes)
      buf.write_int_le(image.to_raw())
      buf.write_int_le(image_fit_to_tag(fit))
      match source_rect {
        Some(sr) => {
          buf.write_int_le(1)
          buf.write_int_le(0)
          write_rect(buf, dest_rect)
          write_rect(buf, sr)
        }
        None => {
          buf.write_int_le(0)
          buf.write_int_le(0)
          write_rect(buf, dest_rect)
          write_rect(buf, @math.Rect::empty())
        }
      }
      write_corner_radii(buf, radii)
    }
  }
}

///|
/// Reusable 8-byte naturally aligned little-endian binary wire encoder.
///
/// Reuses an internal `@buffer.Buffer` across frames via `reset()` so per-frame
/// native C-FFI submission avoids repeated large scratch-buffer allocations.
pub struct WireEncoder {
  priv buf : @buffer.Buffer
}

///|
/// Creates a new `WireEncoder` with an optional initial scratch capacity in bytes.
pub fn WireEncoder::new(capacity~ : Int32 = 256) -> WireEncoder {
  let cap = if capacity < 0 { 0 } else { capacity }
  { buf: @buffer.Buffer(capacity=cap), }
}

///|
/// Clears the internal scratch buffer while preserving allocated capacity.
pub fn WireEncoder::reset(self : WireEncoder) -> Unit {
  self.buf.reset()
}

///|
/// Byte length currently stored in the scratch buffer (from the last `encode`).
pub fn WireEncoder::last_byte_length(self : WireEncoder) -> Int32 {
  self.buf.length()
}

///|
/// Encodes `frame` into a freshly snapshotted, 8-byte naturally aligned
/// little-endian `Bytes` payload using the encoder's reusable scratch buffer.
pub fn WireEncoder::encode(self : WireEncoder, frame : DisplayFrame) -> Bytes {
  self.buf.reset()
  let damage_count = frame.damage_rects.length()
  let command_count = frame.ops.length()
  let mut expected_total = WIRE_HEADER_BYTES + damage_count * WIRE_RECT_BYTES
  for i = 0; i < command_count; i = i + 1 {
    expected_total = expected_total + op_record_bytes(frame.ops[i])
  }
  let flags = if frame.pixel_snapped { WIRE_FLAG_PIXEL_SNAPPED } else { 0 }

  // 24-byte fixed little-endian frame header.
  self.buf.write_uint_le(WIRE_MAGIC)
  self.buf.write_int_le(WIRE_VERSION)
  self.buf.write_int_le(damage_count)
  self.buf.write_int_le(command_count)
  self.buf.write_int_le(expected_total)
  self.buf.write_int_le(flags)

  // Damage rectangles (32 bytes each).
  for i = 0; i < damage_count; i = i + 1 {
    write_rect(self.buf, frame.damage_rects[i])
  }

  // Naturally 8-byte aligned command records.
  for i = 0; i < command_count; i = i + 1 {
    write_op(self.buf, frame.ops[i])
  }

  let written = self.buf.length()
  if written != expected_total || written % WIRE_ALIGNMENT != 0 {
    abort("WireEncoder invariant violated: unaligned or mismatched byte length")
  }
  self.buf.to_bytes()
}

///|
/// One-shot convenience wrapper encoding `frame` into 8-byte naturally aligned
/// little-endian binary wire format.
pub fn encode_frame(frame : DisplayFrame) -> Bytes {
  let encoder = WireEncoder::new()
  encoder.encode(frame)
}
