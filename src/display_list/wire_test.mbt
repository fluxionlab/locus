///|
fn patch_u32_le(src : Bytes, offset : Int32, value : UInt32) -> Bytes {
  let arr = src.to_array()
  arr[offset] = (value & 0xFFU).to_byte()
  arr[offset + 1] = ((value >> 8) & 0xFFU).to_byte()
  arr[offset + 2] = ((value >> 16) & 0xFFU).to_byte()
  arr[offset + 3] = ((value >> 24) & 0xFFU).to_byte()
  Bytes::from_array(arr)
}

///|
fn patch_i32_le(src : Bytes, offset : Int32, value : Int32) -> Bytes {
  patch_u32_le(src, offset, value.reinterpret_as_uint())
}

///|
fn patch_u64_le(src : Bytes, offset : Int32, value : UInt64) -> Bytes {
  let lo = (value & 0xFFFF_FFFFUL).to_uint()
  let hi = ((value >> 32) & 0xFFFF_FFFFUL).to_uint()
  patch_u32_le(patch_u32_le(src, offset, lo), offset + 4, hi)
}

///|
fn patch_double_le(src : Bytes, offset : Int32, value : Double) -> Bytes {
  patch_u64_le(src, offset, value.reinterpret_as_uint64())
}

///|
fn append_zero_bytes(src : Bytes, extra : Int32) -> Bytes {
  let arr = src.to_array()
  for i = 0; i < extra; i = i + 1 {
    arr.push(b'\x00')
  }
  Bytes::from_array(arr)
}

///|
fn truncate_bytes(src : Bytes, new_len : Int32) -> Bytes {
  let arr : Array[Byte] = []
  for i = 0; i < new_len; i = i + 1 {
    arr.push(src[i])
  }
  Bytes::from_array(arr)
}

///|
fn sample_bezier_path(rule : @primitive.FillRule) -> @primitive.VectorPath {
  let pb = @primitive.VectorPathBuilder::new(fill_rule=rule)
  pb.move_to(@math.Vec2::new(1.25, 2.5))
  pb.line_to(@math.Vec2::new(40.75, 2.5))
  pb.quad_to(@math.Vec2::new(60.0, 20.0), @math.Vec2::new(40.75, 45.0))
  pb.cubic_to(
    @math.Vec2::new(30.0, 60.0),
    @math.Vec2::new(10.0, 55.0),
    @math.Vec2::new(1.25, 45.0),
  )
  pb.close()
  pb.build()
}

///|
test "empty static frame 24-byte LE header layout and pixel_snapped flag" {
  let empty = @display_list.DisplayFrame::empty()
  let encoded = @display_list.encode_frame(empty)
  assert_eq(encoded.length(), 24)
  assert_eq(encoded.length() % @display_list.WIRE_ALIGNMENT, 0)
  // Magic ASCII "LCDS" in little-endian: 0x4C, 0x43, 0x44, 0x53.
  assert_eq(encoded[0], b'\x4C')
  assert_eq(encoded[1], b'\x43')
  assert_eq(encoded[2], b'\x44')
  assert_eq(encoded[3], b'\x53')
  // Version = 1 LE.
  assert_eq(encoded[4], b'\x01')
  assert_eq(encoded[5], b'\x00')
  // byte_length = 24 (0x18) LE at offset 16.
  assert_eq(encoded[16], b'\x18')
  assert_eq(encoded[17], b'\x00')
  // flags = 0 at offset 20.
  assert_eq(encoded[20], b'\x00')

  match @display_list.inspect_wire_layout(encoded) {
    Ok((hdr, spans)) => {
      assert_eq(hdr.magic(), @display_list.WIRE_MAGIC)
      assert_eq(hdr.version(), @display_list.WIRE_VERSION)
      assert_eq(hdr.damage_count(), 0)
      assert_eq(hdr.command_count(), 0)
      assert_eq(hdr.byte_length(), 24)
      assert_eq(hdr.flags(), 0)
      assert_false(hdr.is_pixel_snapped())
      assert_eq(spans.length(), 0)
    }
    Err(_) => fail("unexpected layout error")
  }
  assert_eq(@display_list.decode_frame(encoded), Ok(empty))

  // Frame with pixel_snapped = true and 2 damage rects.
  let snapped_frame = @display_list.DisplayFrame::from_parts(
    [
      @math.Rect::new(0.0, 0.0, 100.0, 50.0),
      @math.Rect::new(200.0, 300.0, 40.5, 60.25),
    ],
    [],
    pixel_snapped=true,
  )
  let snapped_bytes = @display_list.encode_frame(snapped_frame)
  assert_eq(
    snapped_bytes.length(),
    @display_list.WIRE_HEADER_BYTES + 2 * @display_list.WIRE_RECT_BYTES,
  )
  assert_eq(snapped_bytes[20], b'\x01')
  match @display_list.inspect_wire_layout(snapped_bytes) {
    Ok((hdr, spans)) => {
      assert_eq(hdr.damage_count(), 2)
      assert_eq(hdr.command_count(), 0)
      assert_eq(hdr.byte_length(), 88)
      assert_eq(hdr.flags(), @display_list.WIRE_FLAG_PIXEL_SNAPPED)
      assert_true(hdr.is_pixel_snapped())
      assert_eq(spans.length(), 0)
    }
    Err(_) => fail("unexpected layout error")
  }
  assert_eq(@display_list.decode_frame(snapped_bytes), Ok(snapped_frame))
}

///|
test "all 17 RenderOp variants and nested payloads lossless round-trip and 8-byte alignment" {
  let c_precise = @math.Color::from_rgba(
    0.1234567890123456, 0.25, 0.875, 0.9375,
  )
  let c_accent = @math.Color::from_rgba(0.95, 0.2, 0.1, 0.75)
  let c_dark = @math.Color::from_rgba(0.05, 0.05, 0.1, 0.4)

  let lin_paint = @primitive.Paint::linear_gradient(
    @math.Vec2::new(0.0, 0.0),
    @math.Vec2::new(120.5, 80.25),
    [
      @primitive.GradientStop::new(0.0, c_precise),
      @primitive.GradientStop::new(0.5, c_accent),
      @primitive.GradientStop::new(1.0, c_dark),
    ],
  )
  let rad_paint = @primitive.Paint::radial_gradient(
    @math.Vec2::new(50.0, 50.0),
    75.5,
    [
      @primitive.GradientStop::new(0.0, @math.Color::white()),
      @primitive.GradientStop::new(1.0, @math.Color::transparent()),
    ],
  )
  let empty_lin = @primitive.Paint::linear_gradient(
    @math.Vec2::zero(),
    @math.Vec2::new(10.0, 0.0),
    [],
  )
  let empty_rad = @primitive.Paint::radial_gradient(@math.Vec2::zero(), 0.0, [])

  let radii_ellip = @math.CornerRadii::from_elliptical(
    @math.Vec2::new(4.0, 8.0),
    @math.Vec2::new(12.5, 6.25),
    @math.Vec2::zero(),
    @math.Vec2::new(3.0, 3.0),
  )
  let rect_a = @math.Rect::new(10.5, 20.25, 160.0, 90.5)
  let rrect_a = @math.RoundedRect::new(rect_a, radii_ellip)
  let path_nz = sample_bezier_path(@primitive.FillRule::NonZero)
  let path_eo = sample_bezier_path(@primitive.FillRule::EvenOdd)
  let path_empty = @primitive.VectorPath::empty(
    fill_rule=@primitive.FillRule::EvenOdd,
  )

  let stroke_butt_miter_center = @primitive.StrokeStyle::new(
    2.5,
    @primitive.Paint::solid(c_precise),
    cap=@primitive.StrokeCap::Butt,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=4.5,
    alignment=@primitive.StrokeAlignment::Center,
  )
  let stroke_round_round_inside = @primitive.StrokeStyle::new(
    3.0,
    lin_paint,
    cap=@primitive.StrokeCap::Round,
    join=@primitive.StrokeJoin::Round,
    miter_limit=1.0,
    alignment=@primitive.StrokeAlignment::Inside,
  )
  let stroke_square_bevel_outside = @primitive.StrokeStyle::new(
    0.0,
    rad_paint,
    cap=@primitive.StrokeCap::Square,
    join=@primitive.StrokeJoin::Bevel,
    miter_limit=10.0,
    alignment=@primitive.StrokeAlignment::Outside,
  )

  let outer_shadow = @primitive.BoxShadow::new(
    @math.Vec2::new(4.0, 8.5),
    12.25,
    -2.5,
    c_dark,
    inset=false,
  )
  let inset_shadow = @primitive.BoxShadow::new(
    @math.Vec2::new(-1.5, 2.0),
    0.0,
    3.0,
    c_accent,
    inset=true,
  )

  let ops : Array[@display_list.RenderOp] = [
    // 1. PushTransform
    @display_list.RenderOp::push_transform(
      @math.Transform2D::from_components(1.5, 0.25, -0.25, 1.5, 100.5, -50.25),
    ),
    // 3. PushClipRect
    @display_list.RenderOp::push_clip_rect(rect_a),
    // 4. PushClipRoundedRect
    @display_list.RenderOp::push_clip_rounded_rect(rrect_a),
    // 5. PushClipPath (with Bezier commands + empty path)
    @display_list.RenderOp::push_clip_path(path_nz),
    @display_list.RenderOp::push_clip_path(path_empty),
    // 7. PushOpacityLayer across all 10 BlendModes
    @display_list.RenderOp::push_opacity_layer(
      0.75,
      rect_a,
      blend_mode=@primitive.BlendMode::Normal,
    ),
    @display_list.RenderOp::push_opacity_layer(
      0.5,
      @math.Rect::empty(),
      blend_mode=@primitive.BlendMode::Multiply,
    ),
    @display_list.RenderOp::push_opacity_layer(
      1.0,
      rect_a,
      blend_mode=@primitive.BlendMode::Screen,
    ),
    @display_list.RenderOp::push_opacity_layer(
      0.0,
      rect_a,
      blend_mode=@primitive.BlendMode::Overlay,
    ),
    @display_list.RenderOp::push_opacity_layer(
      0.25,
      rect_a,
      blend_mode=@primitive.BlendMode::Darken,
    ),
    @display_list.RenderOp::push_opacity_layer(
      0.35,
      rect_a,
      blend_mode=@primitive.BlendMode::Lighten,
    ),
    @display_list.RenderOp::push_opacity_layer(
      0.45,
      rect_a,
      blend_mode=@primitive.BlendMode::PlusLighter,
    ),
    @display_list.RenderOp::push_opacity_layer(
      0.55,
      rect_a,
      blend_mode=@primitive.BlendMode::SrcIn,
    ),
    @display_list.RenderOp::push_opacity_layer(
      0.65,
      rect_a,
      blend_mode=@primitive.BlendMode::DstIn,
    ),
    @display_list.RenderOp::push_opacity_layer(
      0.85,
      rect_a,
      blend_mode=@primitive.BlendMode::Clear,
    ),
    // 9. DrawRectFill (all 4 Paint variants + empty gradients)
    @display_list.RenderOp::draw_rect_fill(rect_a, @primitive.Paint::None),
    @display_list.RenderOp::draw_rect_fill(
      rect_a,
      @primitive.Paint::solid(c_precise),
    ),
    @display_list.RenderOp::draw_rect_fill(rect_a, lin_paint),
    @display_list.RenderOp::draw_rect_fill(rect_a, rad_paint),
    @display_list.RenderOp::draw_rect_fill(rect_a, empty_lin),
    @display_list.RenderOp::draw_rect_fill(rect_a, empty_rad),
    // 10. DrawRectStroke
    @display_list.RenderOp::draw_rect_stroke(rect_a, stroke_butt_miter_center),
    // 11. DrawRoundedRectFill
    @display_list.RenderOp::draw_rounded_rect_fill(rrect_a, lin_paint),
    @display_list.RenderOp::draw_rounded_rect_fill(
      @math.RoundedRect::empty(),
      @primitive.Paint::None,
    ),
    // 12. DrawRoundedRectStroke
    @display_list.RenderOp::draw_rounded_rect_stroke(
      rrect_a, stroke_round_round_inside,
    ),
    // 13. DrawBoxShadow (outer + inset)
    @display_list.RenderOp::draw_box_shadow(rrect_a, outer_shadow),
    @display_list.RenderOp::draw_box_shadow(rrect_a, inset_shadow),
    // 14. DrawPathFill
    @display_list.RenderOp::draw_path_fill(path_nz, rad_paint),
    @display_list.RenderOp::draw_path_fill(path_eo, @primitive.Paint::None),
    // 15. DrawPathStroke
    @display_list.RenderOp::draw_path_stroke(
      path_eo, stroke_square_bevel_outside,
    ),
    // 16. DrawTextRun (all 4 TextDecorations, baseline Some/None, deco_color Some/None)
    @display_list.RenderOp::draw_text_run(
      @primitive.ShapedTextId::from_raw(42),
      rect_a,
      @primitive.TextRunVisual::new(
        c_precise,
        decoration=@primitive.TextDecoration::Underline,
        decoration_color=Some(c_accent),
        decoration_thickness=1.75,
      ),
      baseline=Some(14.5),
    ),
    @display_list.RenderOp::draw_text_run(
      @primitive.ShapedTextId::none(),
      @math.Rect::empty(),
      @primitive.TextRunVisual::new(
        c_dark,
        decoration=@primitive.TextDecoration::None,
        decoration_color=None,
        decoration_thickness=0.0,
      ),
      baseline=None,
    ),
    @display_list.RenderOp::draw_text_run(
      @primitive.ShapedTextId::from_raw(7),
      rect_a,
      @primitive.TextRunVisual::new(
        c_accent,
        decoration=@primitive.TextDecoration::LineThrough,
      ),
      baseline=Some(0.0),
    ),
    @display_list.RenderOp::draw_text_run(
      @primitive.ShapedTextId::from_raw(8),
      rect_a,
      @primitive.TextRunVisual::new(
        c_precise,
        decoration=@primitive.TextDecoration::Overline,
      ),
    ),
    // 17. DrawImage (all 5 ImageFits, source_rect Some/None, elliptical radii)
    @display_list.RenderOp::draw_image(
      @primitive.ImageId::from_raw(101),
      rect_a,
      source_rect=Some(@math.Rect::new(0.0, 0.0, 64.0, 64.0)),
      fit=@primitive.ImageFit::Fill,
      radii=radii_ellip,
    ),
    @display_list.RenderOp::draw_image(
      @primitive.ImageId::from_raw(102),
      rect_a,
      source_rect=None,
      fit=@primitive.ImageFit::Contain,
    ),
    @display_list.RenderOp::draw_image(
      @primitive.ImageId::from_raw(103),
      rect_a,
      fit=@primitive.ImageFit::Cover,
    ),
    @display_list.RenderOp::draw_image(
      @primitive.ImageId::from_raw(104),
      rect_a,
      fit=@primitive.ImageFit::ScaleDown,
    ),
    @display_list.RenderOp::draw_image(
      @primitive.ImageId::none(),
      rect_a,
      fit=@primitive.ImageFit::None,
    ),
    // 8. PopOpacityLayer x 10
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_opacity_layer(),
    // 6. PopClip x 4
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_clip(),
    // 2. PopTransform
    @display_list.RenderOp::pop_transform(),
  ]

  let frame = @display_list.DisplayFrame::from_parts(
    [@math.Rect::new(0.0, 0.0, 1920.0, 1080.0)],
    ops,
    pixel_snapped=true,
  )
  assert_true(frame.is_stack_balanced())

  let bytes = @display_list.encode_frame(frame)
  assert_eq(bytes.length() % 8, 0)

  // Verify layout spans and exact opcode coverage (all 17 opcodes 1..=17 present).
  match @display_list.inspect_wire_layout(bytes) {
    Ok((hdr, spans)) => {
      assert_eq(hdr.damage_count(), 1)
      assert_eq(hdr.command_count(), ops.length())
      assert_eq(hdr.byte_length(), bytes.length())
      assert_eq(spans.length(), ops.length())

      let seen : Array[Bool] = Array::make(18, false)
      let mut expected_off = 24 + 32
      for i = 0; i < spans.length(); i = i + 1 {
        let sp = spans[i]
        assert_true(sp.is_aligned())
        assert_eq(sp.byte_offset(), expected_off)
        assert_eq(sp.byte_offset() % 8, 0)
        assert_eq(sp.record_bytes() % 8, 0)
        assert_true(sp.record_bytes() >= 8)
        seen[sp.opcode()] = true
        expected_off = expected_off + sp.record_bytes()
      }
      assert_eq(expected_off, bytes.length())
      for op_code = 1; op_code <= 17; op_code = op_code + 1 {
        assert_true(seen[op_code])
      }
      // Spot-check fixed record sizes from D-04.
      assert_eq(spans[0].opcode(), 1)
      assert_eq(spans[0].record_bytes(), 56) // PushTransform
      assert_eq(spans[1].opcode(), 3)
      assert_eq(spans[1].record_bytes(), 40) // PushClipRect
      assert_eq(spans[2].opcode(), 4)
      assert_eq(spans[2].record_bytes(), 104) // PushClipRoundedRect
      assert_eq(spans[5].opcode(), 7)
      assert_eq(spans[5].record_bytes(), 56) // PushOpacityLayer
      assert_eq(spans[25].opcode(), 13)
      assert_eq(spans[25].record_bytes(), 176) // DrawBoxShadow
      assert_eq(spans[30].opcode(), 16)
      assert_eq(spans[30].record_bytes(), 136) // DrawTextRun
      assert_eq(spans[34].opcode(), 17)
      assert_eq(spans[34].record_bytes(), 152) // DrawImage
      assert_eq(spans[spans.length() - 1].opcode(), 2)
      assert_eq(spans[spans.length() - 1].record_bytes(), 8) // PopTransform
    }
    Err(_) => fail("inspect_wire_layout failed")
  }

  // Exact structural & bit-level round-trip.
  match @display_list.decode_frame(bytes) {
    Ok(decoded) => {
      assert_eq(decoded, frame)
      // Re-encoding decoded frame must produce bit-identical bytes.
      assert_eq(@display_list.encode_frame(decoded), bytes)
    }
    Err(_) => fail("decode_frame failed")
  }
}

///|
test "IEEE-754 f64 precision extremes and SceneGraph build_display_list round-trip" {
  // Large 1e7 px virtual scroll coordinates + subnormal + exact fractions.
  let extreme_ops : Array[@display_list.RenderOp] = [
    @display_list.RenderOp::push_transform(
      @math.Transform2D::from_components(
        1.0, 5.0e-324, -1.0e-12, 1.0, 10000000.333333334, -10000000.666666666,
      ),
    ),
    @display_list.RenderOp::draw_rect_fill(
      @math.Rect::new(10000000.125, -9999999.875, 1.0e100, 0.000000001),
      @primitive.Paint::solid(
        @math.Color::from_rgba(0.3333333333333333, 0.6666666666666666, 0.0, 1.0),
      ),
    ),
    @display_list.RenderOp::pop_transform(),
  ]
  let extreme_frame = @display_list.DisplayFrame::from_parts(
    [@math.Rect::new(10000000.0, 20000000.0, 1920.0, 1080.0)],
    extreme_ops,
  )
  let extreme_bytes = @display_list.encode_frame(extreme_frame)
  assert_eq(@display_list.decode_frame(extreme_bytes), Ok(extreme_frame))

  // Real SceneGraph -> build_display_list -> encode_frame -> decode_frame == Ok(frame).
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let card = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::new(
        fill=@primitive.Paint::solid(@math.Color::from_rgb8(24, 32, 48)),
        radii=@math.CornerRadii::uniform(12.0),
        stroke=Some(
          @primitive.StrokeStyle::solid(
            1.5,
            @math.Color::from_rgb8(90, 140, 255),
          ),
        ),
        shadows=[
          @primitive.BoxShadow::new(
            @math.Vec2::new(0.0, 6.0),
            10.0,
            2.0,
            @math.Color::from_rgba(0.0, 0.0, 0.0, 0.35),
          ),
        ],
      ),
      opacity=0.9,
      clip=@primitive.ClipShape::rounded_rect(
        @math.RoundedRect::uniform(
          @math.Rect::new(0.0, 0.0, 300.0, 200.0),
          12.0,
        ),
      ),
    ),
    rect=@math.Rect::new(40.0, 50.0, 300.0, 200.0),
    scroll_offset=@math.Vec2::new(0.0, 1250000.5),
  )
  let label = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(
        @math.Color::white(),
        decoration=@primitive.TextDecoration::Underline,
      ),
    ),
    rect=@math.Rect::new(16.0, 1250020.5, 220.0, 24.0),
  )
  assert_true(
    scene.set_shaped_text(label, @primitive.ShapedTextId::from_raw(55)),
  )
  assert_true(scene.set_first_baseline(label, Some(18.25)))
  assert_true(scene.append_child(scene.root(), card))
  assert_true(scene.append_child(card, label))

  let damage = scene.flush_frame()
  let (built, stats) = @display_list.build_display_list_with_stats(
    scene,
    damage,
    config=@display_list.DisplayListConfig::with_pixel_snap(2.0),
  )
  assert_true(stats.visited_nodes() >= 3)
  assert_true(built.op_count() > 0)
  assert_true(built.is_stack_balanced())
  let wire = @display_list.encode_frame(built)
  assert_eq(@display_list.decode_frame(wire), Ok(built))

  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "WireEncoder cross-frame buffer reuse without stale residue or snapshot mutation" {
  let encoder = @display_list.WireEncoder::new(capacity=64)

  // Large frame with 40 ops.
  let big_ops : Array[@display_list.RenderOp] = []
  for i = 0; i < 40; i = i + 1 {
    big_ops.push(
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(i.to_double() * 10.0, 0.0, 8.0, 8.0),
        @primitive.Paint::solid(@math.Color::from_rgb8(i * 5, 100, 200)),
      ),
    )
  }
  let big_frame = @display_list.DisplayFrame::from_parts(
    [@math.Rect::new(0.0, 0.0, 500.0, 50.0)],
    big_ops,
  )
  let small_frame = @display_list.DisplayFrame::from_parts(
    [@math.Rect::new(1.0, 2.0, 3.0, 4.0)],
    [
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(1.0, 2.0, 3.0, 4.0),
        @primitive.Paint::None,
      ),
    ],
  )
  let empty_frame = @display_list.DisplayFrame::empty()

  let b_big = encoder.encode(big_frame)
  assert_eq(encoder.last_byte_length(), b_big.length())
  assert_eq(b_big, @display_list.encode_frame(big_frame))

  let b_small = encoder.encode(small_frame)
  assert_eq(encoder.last_byte_length(), b_small.length())
  assert_eq(b_small, @display_list.encode_frame(small_frame))
  assert_true(b_small.length() < b_big.length())

  let b_empty = encoder.encode(empty_frame)
  assert_eq(encoder.last_byte_length(), 24)
  assert_eq(b_empty, @display_list.encode_frame(empty_frame))

  // Previous snapshots must remain untouched and decodable.
  assert_eq(@display_list.decode_frame(b_big), Ok(big_frame))
  assert_eq(@display_list.decode_frame(b_small), Ok(small_frame))
  assert_eq(@display_list.decode_frame(b_empty), Ok(empty_frame))

  encoder.reset()
  assert_eq(encoder.last_byte_length(), 0)
  let b_big2 = encoder.encode(big_frame)
  assert_eq(b_big2, b_big)
}

///|
test "malformed header, framing, alignment, overflow counts, and trailing bytes rejected" {
  // Empty and short headers.
  assert_eq(
    @display_list.decode_frame(b""),
    Err(@display_list.WireError::TruncatedHeader),
  )
  assert_eq(
    @display_list.decode_frame(Bytes::make(23, b'\x00')),
    Err(@display_list.WireError::TruncatedHeader),
  )
  assert_eq(
    @display_list.inspect_wire_layout(Bytes::make(12, b'\x00')),
    Err(@display_list.WireError::TruncatedHeader),
  )

  let base = @display_list.encode_frame(@display_list.DisplayFrame::empty())

  // Wrong magic.
  let bad_magic = patch_u32_le(base, 0, 0xDEADBEEFU)
  assert_eq(
    @display_list.decode_frame(bad_magic),
    Err(@display_list.WireError::InvalidMagic(0xDEADBEEFU)),
  )

  // Unsupported version.
  let bad_ver = patch_i32_le(base, 4, 2)
  assert_eq(
    @display_list.decode_frame(bad_ver),
    Err(@display_list.WireError::UnsupportedVersion(2)),
  )
  let bad_ver0 = patch_i32_le(base, 4, 0)
  assert_eq(
    @display_list.decode_frame(bad_ver0),
    Err(@display_list.WireError::UnsupportedVersion(0)),
  )

  // Invalid reserved flag bits.
  let bad_flags = patch_i32_le(base, 20, 2)
  assert_eq(
    @display_list.decode_frame(bad_flags),
    Err(@display_list.WireError::InvalidFlags(2)),
  )

  // Negative damage_count and command_count.
  let neg_dmg = patch_i32_le(base, 8, -1)
  assert_eq(
    @display_list.decode_frame(neg_dmg),
    Err(@display_list.WireError::NegativeCount(-1)),
  )
  let neg_cmd = patch_i32_le(base, 12, -3)
  assert_eq(
    @display_list.decode_frame(neg_cmd),
    Err(@display_list.WireError::NegativeCount(-3)),
  )

  // Unaligned total byte_length (28 bytes, header declares 28).
  let unaligned_total = patch_i32_le(append_zero_bytes(base, 4), 16, 28)
  assert_eq(
    @display_list.decode_frame(unaligned_total),
    Err(@display_list.WireError::UnalignedLength(28)),
  )

  // Header byte_length mismatch (buffer truncated or extra bytes appended).
  let extra_unannounced = append_zero_bytes(base, 8)
  assert_eq(
    @display_list.decode_frame(extra_unannounced),
    Err(@display_list.WireError::LengthMismatch(expected=24, actual=32)),
  )
  let declared_smaller = patch_i32_le(base, 16, 16)
  assert_eq(
    @display_list.decode_frame(declared_smaller),
    Err(@display_list.WireError::LengthMismatch(expected=16, actual=24)),
  )

  // Trailing 8 bytes inside declared byte_length after all commands.
  let trailing = patch_i32_le(append_zero_bytes(base, 8), 16, 32)
  assert_eq(
    @display_list.decode_frame(trailing),
    Err(@display_list.WireError::TrailingBytes(offset=24)),
  )
  assert_eq(
    @display_list.inspect_wire_layout(trailing),
    Err(@display_list.WireError::TrailingBytes(offset=24)),
  )

  // Huge damage_count / command_count (Int32 multiplication overflow guard).
  let huge_dmg = patch_i32_le(base, 8, 0x10000000)
  assert_eq(
    @display_list.decode_frame(huge_dmg),
    Err(@display_list.WireError::TruncatedPayload(offset=24)),
  )
  let huge_cmd = patch_i32_le(base, 12, 0x10000000)
  assert_eq(
    @display_list.decode_frame(huge_cmd),
    Err(@display_list.WireError::TruncatedPayload(offset=24)),
  )
}

///|
test "malformed records, padding, opcodes, enum tags, and sub-counts rejected" {
  // Base frame with PushTransform (56 B at offset 24) + PopTransform (8 B at offset 80).
  let xf_frame = @display_list.DisplayFrame::from_parts([], [
    @display_list.RenderOp::push_transform(
      @math.Transform2D::translate(5.0, 6.0),
    ),
    @display_list.RenderOp::pop_transform(),
  ])
  let xf_bytes = @display_list.encode_frame(xf_frame)
  assert_eq(xf_bytes.length(), 88)

  // Unknown opcode (0 and 18).
  assert_eq(
    @display_list.decode_frame(patch_i32_le(xf_bytes, 24, 0)),
    Err(@display_list.WireError::UnknownOpcode(offset=24, opcode=0)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(xf_bytes, 24, 18)),
    Err(@display_list.WireError::UnknownOpcode(offset=24, opcode=18)),
  )

  // Unaligned record_bytes (12 and 4).
  assert_eq(
    @display_list.decode_frame(patch_i32_le(xf_bytes, 28, 12)),
    Err(@display_list.WireError::UnalignedRecord(offset=24, record_bytes=12)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(xf_bytes, 28, 4)),
    Err(@display_list.WireError::UnalignedRecord(offset=24, record_bytes=4)),
  )

  // record_bytes exceeding buffer -> TruncatedPayload.
  assert_eq(
    @display_list.decode_frame(patch_i32_le(xf_bytes, 28, 200)),
    Err(@display_list.WireError::TruncatedPayload(offset=24)),
  )

  // Truncated mid-frame -> LengthMismatch.
  assert_eq(
    @display_list.decode_frame(truncate_bytes(xf_bytes, 48)),
    Err(@display_list.WireError::LengthMismatch(expected=88, actual=48)),
  )

  // Fixed record length mismatch (PushTransform claiming 48 bytes instead of 56).
  assert_eq(
    @display_list.decode_frame(patch_i32_le(xf_bytes, 28, 48)),
    Err(
      @display_list.WireError::RecordLengthMismatch(
        offset=24,
        expected=56,
        actual=48,
      ),
    ),
  )

  // Variable record length mismatch: DrawRectFill(None) is 48 B; pad with +8 B and set record_bytes=56, byte_length=80.
  let rect_none = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
        @primitive.Paint::None,
      ),
    ]),
  )
  assert_eq(rect_none.length(), 72)
  let inflated_rec = patch_i32_le(
    patch_i32_le(append_zero_bytes(rect_none, 8), 16, 80),
    28,
    56,
  )
  assert_eq(
    @display_list.decode_frame(inflated_rec),
    Err(
      @display_list.WireError::RecordLengthMismatch(
        offset=24,
        expected=48,
        actual=56,
      ),
    ),
  )

  // Paint::None non-zero aux word at offset 24 + 8 + 32 + 4 = 68.
  assert_eq(
    @display_list.decode_frame(patch_i32_le(rect_none, 68, 1)),
    Err(@display_list.WireError::NonZeroPadding(offset=68)),
  )
  // Invalid Paint enum tag at offset 64.
  assert_eq(
    @display_list.decode_frame(patch_i32_le(rect_none, 64, 9)),
    Err(@display_list.WireError::InvalidEnumTag(offset=64, tag=9)),
  )

  // Non-zero padding and invalid BlendMode in PushOpacityLayer (offset 24: header 8 + opacity 8 + rect 32 + blend 4 + pad 4).
  let layer_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_opacity_layer(
        0.5,
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
      ),
      @display_list.RenderOp::pop_opacity_layer(),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(layer_bytes, 24 + 48, 99)),
    Err(@display_list.WireError::InvalidEnumTag(offset=72, tag=99)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(layer_bytes, 24 + 52, 1)),
    Err(@display_list.WireError::NonZeroPadding(offset=76)),
  )

  // Invalid StrokeCap / StrokeJoin / StrokeAlignment / StrokeStyle pad.
  // DrawRectStroke at offset 24: header(8) + rect(32) + width(8) + miter(8) + cap(4@80) + join(4@84) + align(4@88) + pad(4@92) + paint...
  let stroke_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_stroke(
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
        @primitive.StrokeStyle::solid(2.0, @math.Color::black()),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(stroke_bytes, 80, 5)),
    Err(@display_list.WireError::InvalidEnumTag(offset=80, tag=5)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(stroke_bytes, 84, 5)),
    Err(@display_list.WireError::InvalidEnumTag(offset=84, tag=5)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(stroke_bytes, 88, 5)),
    Err(@display_list.WireError::InvalidEnumTag(offset=88, tag=5)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(stroke_bytes, 92, 1)),
    Err(@display_list.WireError::NonZeroPadding(offset=92)),
  )

  // BoxShadow invalid inset bool and non-zero pad.
  // DrawBoxShadow at 24: header(8) + rrect(96) + offset(16) + blur(8) + spread(8) + color(32) + inset(4@192) + pad(4@196).
  let shadow_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_box_shadow(
        @math.RoundedRect::from_rect(@math.Rect::new(0.0, 0.0, 20.0, 20.0)),
        @primitive.BoxShadow::new(
          @math.Vec2::zero(),
          4.0,
          0.0,
          @math.Color::black(),
        ),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(shadow_bytes, 192, 2)),
    Err(@display_list.WireError::InvalidEnumTag(offset=192, tag=2)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(shadow_bytes, 196, 7)),
    Err(@display_list.WireError::NonZeroPadding(offset=196)),
  )

  // VectorPath invalid FillRule, negative cmd_count, huge cmd_count, invalid PathCommand tag, non-zero cmd pad.
  // PushClipPath at 24: header(8) + fill_rule(4@32) + cmd_count(4@36) + cmd0_tag(4@40) + cmd0_pad(4@44)...
  let path_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_clip_path(
        sample_bezier_path(@primitive.FillRule::NonZero),
      ),
      @display_list.RenderOp::pop_clip(),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(path_bytes, 32, 4)),
    Err(@display_list.WireError::InvalidEnumTag(offset=32, tag=4)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(path_bytes, 36, -1)),
    Err(@display_list.WireError::NegativeCount(-1)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(path_bytes, 36, 0x10000000)),
    Err(@display_list.WireError::TruncatedPayload(offset=40)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(path_bytes, 40, 9)),
    Err(@display_list.WireError::InvalidEnumTag(offset=40, tag=9)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(path_bytes, 44, 1)),
    Err(@display_list.WireError::NonZeroPadding(offset=44)),
  )

  // Negative & huge stop_count in LinearGradient.
  // DrawRectFill at 24: header(8) + rect(32) + paint_kind(4@64) + stop_count(4@68).
  let grad_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
        @primitive.Paint::linear_gradient(
          @math.Vec2::zero(),
          @math.Vec2::new(10.0, 0.0),
          [@primitive.GradientStop::new(0.0, @math.Color::black())],
        ),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(grad_bytes, 68, -2)),
    Err(@display_list.WireError::NegativeCount(-2)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(grad_bytes, 68, 0x10000000)),
    Err(@display_list.WireError::TruncatedPayload(offset=104)),
  )

  // DrawTextRun invalid has_baseline, TextDecoration, has_deco_color.
  // Offset 24: header(8) + raw(4@32) + has_bl(4@36) + bl(8@40) + rect(32@48) + color(32@80) + deco(4@112) + has_dc(4@116)
  let txt_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_text_run(
        @primitive.ShapedTextId::from_raw(1),
        @math.Rect::new(0.0, 0.0, 20.0, 12.0),
        @primitive.TextRunVisual::new(@math.Color::black()),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(txt_bytes, 36, 2)),
    Err(@display_list.WireError::InvalidEnumTag(offset=36, tag=2)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(txt_bytes, 112, 9)),
    Err(@display_list.WireError::InvalidEnumTag(offset=112, tag=9)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(txt_bytes, 116, -1)),
    Err(@display_list.WireError::InvalidEnumTag(offset=116, tag=-1)),
  )

  // DrawImage invalid fit, has_source_rect, pad.
  // Offset 24: header(8) + raw(4@32) + fit(4@36) + has_src(4@40) + pad(4@44).
  let img_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_image(
        @primitive.ImageId::from_raw(1),
        @math.Rect::new(0.0, 0.0, 20.0, 20.0),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(img_bytes, 36, 8)),
    Err(@display_list.WireError::InvalidEnumTag(offset=36, tag=8)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(img_bytes, 40, 3)),
    Err(@display_list.WireError::InvalidEnumTag(offset=40, tag=3)),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(img_bytes, 44, 1)),
    Err(@display_list.WireError::NonZeroPadding(offset=44)),
  )
}

///|
test "non-finite floats and L-05 value-domain violations rejected" {
  let nan_bits : UInt64 = 0x7FF8_0000_0000_0000UL
  let pos_inf_bits : UInt64 = 0x7FF0_0000_0000_0000UL
  let neg_inf_bits : UInt64 = 0xFFF0_0000_0000_0000UL

  // Damage rect NaN / +Inf / -Inf / zero width / negative height / x+width overflow.
  let dmg_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts(
      [@math.Rect::new(0.0, 0.0, 10.0, 10.0)],
      [],
    ),
  )
  assert_eq(
    @display_list.decode_frame(patch_u64_le(dmg_bytes, 24, nan_bits)),
    Err(@display_list.WireError::NonFiniteFloat(offset=24)),
  )
  assert_eq(
    @display_list.decode_frame(patch_u64_le(dmg_bytes, 32, pos_inf_bits)),
    Err(@display_list.WireError::NonFiniteFloat(offset=32)),
  )
  assert_eq(
    @display_list.decode_frame(patch_u64_le(dmg_bytes, 40, neg_inf_bits)),
    Err(@display_list.WireError::NonFiniteFloat(offset=40)),
  )
  // Damage rect strictly requires width > 0 && height > 0.
  assert_eq(
    @display_list.decode_frame(patch_double_le(dmg_bytes, 40, 0.0)),
    Err(@display_list.WireError::InvalidValue(offset=24)),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(dmg_bytes, 48, -1.0)),
    Err(@display_list.WireError::InvalidValue(offset=24)),
  )
  // x + width overflow to +Inf.
  let overflow_dmg = patch_double_le(
    patch_double_le(dmg_bytes, 24, 1.0e308),
    40,
    1.0e308,
  )
  assert_eq(
    @display_list.decode_frame(overflow_dmg),
    Err(@display_list.WireError::InvalidValue(offset=24)),
  )

  // Non-damage rect non-canonical empty (10, 0, 0, 5) and negative width.
  let rfill = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(10.0, 0.0, 5.0, 5.0),
        @primitive.Paint::solid(@math.Color::black()),
      ),
    ]),
  )
  // Rect starts at offset 32 (x@32, y@40, w@48, h@56); Solid color starts at 72 (r@72, g@80, b@88, a@96).
  assert_eq(
    @display_list.decode_frame(patch_double_le(rfill, 48, 0.0)),
    Err(@display_list.WireError::InvalidValue(offset=32)),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(rfill, 48, -2.0)),
    Err(@display_list.WireError::InvalidValue(offset=32)),
  )
  // Out-of-range Color channels (< 0.0 or > 1.0).
  assert_eq(
    @display_list.decode_frame(patch_double_le(rfill, 72, -0.01)),
    Err(@display_list.WireError::InvalidValue(offset=72)),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(rfill, 96, 1.01)),
    Err(@display_list.WireError::InvalidValue(offset=72)),
  )

  // PushOpacityLayer opacity outside [0.0, 1.0] and NaN.
  let layer_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_opacity_layer(
        0.5,
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
      ),
      @display_list.RenderOp::pop_opacity_layer(),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(layer_bytes, 32, -0.1)),
    Err(@display_list.WireError::InvalidValue(offset=32)),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(layer_bytes, 32, 1.1)),
    Err(@display_list.WireError::InvalidValue(offset=32)),
  )
  assert_eq(
    @display_list.decode_frame(patch_u64_le(layer_bytes, 32, nan_bits)),
    Err(@display_list.WireError::NonFiniteFloat(offset=32)),
  )

  // RoundedRect: negative corner radius, half-zero corner radius, non-zero radii on empty rect.
  // PushClipRoundedRect at 24: header(8) + rect(32@32) + tl(16@64) + tr(16@80)...
  let rrect_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_clip_rounded_rect(
        @math.RoundedRect::uniform(@math.Rect::new(0.0, 0.0, 20.0, 20.0), 4.0),
      ),
      @display_list.RenderOp::pop_clip(),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(rrect_bytes, 64, -1.0)),
    Err(@display_list.WireError::InvalidValue(offset=64)),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(rrect_bytes, 72, 0.0)),
    Err(@display_list.WireError::InvalidValue(offset=64)),
  )
  // Empty rect with non-zero radii -> InvalidValue at rect start 32.
  let empty_rect_nonzero_radii = patch_double_le(
    patch_double_le(rrect_bytes, 48, 0.0),
    56,
    0.0,
  )
  assert_eq(
    @display_list.decode_frame(empty_rect_nonzero_radii),
    Err(@display_list.WireError::InvalidValue(offset=32)),
  )

  // StrokeStyle: width < 0.0 and miter_limit < 1.0.
  let stroke_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_stroke(
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
        @primitive.StrokeStyle::solid(2.0, @math.Color::black()),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(stroke_bytes, 64, -0.5)),
    Err(@display_list.WireError::InvalidValue(offset=64)),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(stroke_bytes, 72, 0.5)),
    Err(@display_list.WireError::InvalidValue(offset=72)),
  )

  // BoxShadow: blur_radius < 0.0 (at offset 24 + 8 + 96 + 16 = 144).
  let shadow_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_box_shadow(
        @math.RoundedRect::from_rect(@math.Rect::new(0.0, 0.0, 20.0, 20.0)),
        @primitive.BoxShadow::new(
          @math.Vec2::zero(),
          4.0,
          0.0,
          @math.Color::black(),
        ),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(shadow_bytes, 144, -1.0)),
    Err(@display_list.WireError::InvalidValue(offset=144)),
  )

  // RadialGradient: radius < 0.0 and GradientStop offset outside [0.0, 1.0].
  // DrawRectFill at 24: header(8) + rect(32) + paint_hdr(8@64) + center(16@72) + radius(8@88) + stop0_off(8@96).
  let rad_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
        @primitive.Paint::radial_gradient(@math.Vec2::new(5.0, 5.0), 10.0, [
          @primitive.GradientStop::new(0.5, @math.Color::black()),
        ]),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(rad_bytes, 88, -1.0)),
    Err(@display_list.WireError::InvalidValue(offset=88)),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(rad_bytes, 96, 1.5)),
    Err(@display_list.WireError::InvalidValue(offset=96)),
  )

  // DrawTextRun: raw < 0, decoration_thickness < 0.0, NaN in inactive baseline slot.
  let txt_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_text_run(
        @primitive.ShapedTextId::from_raw(1),
        @math.Rect::new(0.0, 0.0, 20.0, 12.0),
        @primitive.TextRunVisual::new(@math.Color::black()),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(txt_bytes, 32, -5)),
    Err(@display_list.WireError::InvalidValue(offset=32)),
  )
  assert_eq(
    @display_list.decode_frame(patch_u64_le(txt_bytes, 40, nan_bits)),
    Err(@display_list.WireError::NonFiniteFloat(offset=40)),
  )
  assert_eq(
    @display_list.decode_frame(patch_double_le(txt_bytes, 152, -0.25)),
    Err(@display_list.WireError::InvalidValue(offset=152)),
  )

  // DrawImage: raw < 0.
  let img_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_image(
        @primitive.ImageId::from_raw(1),
        @math.Rect::new(0.0, 0.0, 20.0, 20.0),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(img_bytes, 32, -1)),
    Err(@display_list.WireError::InvalidValue(offset=32)),
  )
}

///|
test "state-stack imbalance rejected on wire decode" {
  // Underflow: stray PopClip.
  let underflow_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::pop_clip(),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(underflow_bytes),
    Err(
      @display_list.WireError::UnbalancedStack(
        @display_list.StackBalanceError::Underflow(
          op_index=0,
          found=@display_list.StackKind::Clip,
        ),
      ),
    ),
  )

  // Cross-nested mismatch: PushTransform -> PushClipRect -> PopTransform -> PopClip.
  let mismatch_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_transform(
        @math.Transform2D::translate(1.0, 2.0),
      ),
      @display_list.RenderOp::push_clip_rect(
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
      ),
      @display_list.RenderOp::pop_transform(),
      @display_list.RenderOp::pop_clip(),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(mismatch_bytes),
    Err(
      @display_list.WireError::UnbalancedStack(
        @display_list.StackBalanceError::MismatchedPop(
          op_index=2,
          expected=@display_list.StackKind::Clip,
          found=@display_list.StackKind::Transform,
        ),
      ),
    ),
  )

  // Unclosed PushOpacityLayer.
  let unclosed_bytes = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_opacity_layer(
        0.5,
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(unclosed_bytes),
    Err(
      @display_list.WireError::UnbalancedStack(
        @display_list.StackBalanceError::Unclosed(remaining=[
          @display_list.StackKind::OpacityLayer,
        ]),
      ),
    ),
  )
  // Layout inspection still reports valid record spans even for stack-unbalanced streams.
  match @display_list.inspect_wire_layout(unclosed_bytes) {
    Ok((_, spans)) => {
      assert_eq(spans.length(), 1)
      assert_true(spans[0].is_aligned())
    }
    Err(_) => fail("inspect_wire_layout unexpectedly failed")
  }
}

///|
test "exhaustive prefix-truncation sweep and negative record_bytes never panic" {
  let path = sample_bezier_path(@primitive.FillRule::NonZero)
  let grad = @primitive.Paint::linear_gradient(
    @math.Vec2::new(0.0, 0.0),
    @math.Vec2::new(50.0, 50.0),
    [
      @primitive.GradientStop::new(0.0, @math.Color::black()),
      @primitive.GradientStop::new(1.0, @math.Color::white()),
    ],
  )
  let frame = @display_list.DisplayFrame::from_parts(
    [@math.Rect::new(0.0, 0.0, 100.0, 100.0)],
    [
      @display_list.RenderOp::push_transform(
        @math.Transform2D::translate(4.0, 8.0),
      ),
      @display_list.RenderOp::draw_path_fill(path, grad),
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
        @primitive.Paint::solid(@math.Color::white()),
      ),
      @display_list.RenderOp::pop_transform(),
    ],
  )
  let full = @display_list.encode_frame(frame)
  assert_eq(@display_list.decode_frame(full), Ok(frame))

  // Every single prefix truncation 0 .. full.length() - 1 must return Err without panic,
  // both with the original header byte_length and with byte_length patched to prefix len.
  for cut = 0; cut < full.length(); cut = cut + 1 {
    let prefix = truncate_bytes(full, cut)
    assert_true(@display_list.decode_frame(prefix) is Err(_))
    assert_true(@display_list.inspect_wire_layout(prefix) is Err(_))
    if cut >= 24 && cut % 8 == 0 {
      let patched = patch_i32_le(prefix, 16, cut)
      assert_true(@display_list.decode_frame(patched) is Err(_))
      assert_true(@display_list.inspect_wire_layout(patched) is Err(_))
    }
  }

  // Negative record_bytes (-8) must cleanly return UnalignedRecord (no infinite loop).
  let neg_rec = patch_i32_le(full, 24 + 32 + 4, -8)
  assert_eq(
    @display_list.decode_frame(neg_rec),
    Err(@display_list.WireError::UnalignedRecord(offset=56, record_bytes=-8)),
  )
  assert_eq(
    @display_list.inspect_wire_layout(neg_rec),
    Err(@display_list.WireError::UnalignedRecord(offset=56, record_bytes=-8)),
  )

  // Paint::Solid non-zero aux word must return NonZeroPadding.
  let solid_frame = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(0.0, 0.0, 10.0, 10.0),
        @primitive.Paint::solid(@math.Color::white()),
      ),
    ]),
  )
  assert_eq(
    @display_list.decode_frame(patch_i32_le(solid_frame, 68, 3)),
    Err(@display_list.WireError::NonZeroPadding(offset=68)),
  )
}


///|
fn wrap_envelope(
  payload : Bytes,
  prefix_len : Int32,
  suffix_len : Int32,
) -> (Bytes, BytesView) {
  let arr : Array[Byte] = []
  for i = 0; i < prefix_len; i = i + 1 {
    arr.push(((0xA0 + (i % 16)) & 0xFF).to_byte())
  }
  for i = 0; i < payload.length(); i = i + 1 {
    arr.push(payload[i])
  }
  for i = 0; i < suffix_len; i = i + 1 {
    arr.push(((0x50 + (i % 16)) & 0xFF).to_byte())
  }
  let full = Bytes::from_array(arr)
  (full, full[prefix_len:prefix_len + payload.length()])
}

///|
fn assert_view_and_validator_reject_eq(
  payload : Bytes,
  expected : @display_list.WireError,
) -> Unit raise {
  assert_eq(@display_list.decode_frame(payload), Err(expected))
  assert_eq(@display_list.decode_frame_view(payload[:]), Err(expected))
  assert_eq(@display_list.validate_frame_view(payload[:]), Err(expected))
  // Also verify identical error and relative offset inside a non-zero, non-8-aligned envelope.
  let (_env, sub) = wrap_envelope(payload, 13, 19)
  assert_eq(@display_list.decode_frame_view(sub), Err(expected))
  assert_eq(@display_list.validate_frame_view(sub), Err(expected))
}

///|
fn inflate_single_op_record(raw : Bytes, extra_bytes : Int32) -> Bytes {
  let old_total = raw.length()
  let old_rec_bytes = raw[28].to_int() |
    (raw[29].to_int() << 8) |
    (raw[30].to_int() << 16) |
    (raw[31].to_int() << 24)
  patch_i32_le(
    patch_i32_le(
      append_zero_bytes(raw, extra_bytes),
      16,
      old_total + extra_bytes,
    ),
    28,
    old_rec_bytes + extra_bytes,
  )
}

///|
test "encode_view, decode_frame_view, and validate_frame_view across all 17 opcodes and non-zero offsets" {
  let c1 = @math.Color::from_rgba(0.25, 0.5, 0.75, 1.0)
  let c2 = @math.Color::from_rgba(0.9, 0.1, 0.2, 0.6)
  let lin = @primitive.Paint::linear_gradient(
    @math.Vec2::new(0.0, 0.0),
    @math.Vec2::new(40.0, 20.0),
    [
      @primitive.GradientStop::new(0.0, c1),
      @primitive.GradientStop::new(1.0, c2),
    ],
  )
  let rad = @primitive.Paint::radial_gradient(
    @math.Vec2::new(10.0, 10.0),
    15.0,
    [@primitive.GradientStop::new(0.5, c2)],
  )
  let rect = @math.Rect::new(4.0, 8.0, 64.0, 32.0)
  let rrect = @math.RoundedRect::uniform(rect, 6.0)
  let path = sample_bezier_path(@primitive.FillRule::EvenOdd)
  let stroke = @primitive.StrokeStyle::new(
    2.0,
    lin,
    cap=@primitive.StrokeCap::Round,
    join=@primitive.StrokeJoin::Bevel,
    miter_limit=3.5,
    alignment=@primitive.StrokeAlignment::Inside,
  )
  let shadow = @primitive.BoxShadow::new(
    @math.Vec2::new(2.0, 4.0),
    8.0,
    1.0,
    c2,
    inset=true,
  )
  let ops : Array[@display_list.RenderOp] = [
    @display_list.RenderOp::push_transform(
      @math.Transform2D::translate(12.5, -4.25),
    ),
    @display_list.RenderOp::push_clip_rect(rect),
    @display_list.RenderOp::push_clip_rounded_rect(rrect),
    @display_list.RenderOp::push_clip_path(path),
    @display_list.RenderOp::push_opacity_layer(
      0.8,
      rect,
      blend_mode=@primitive.BlendMode::Multiply,
    ),
    @display_list.RenderOp::draw_rect_fill(rect, @primitive.Paint::solid(c1)),
    @display_list.RenderOp::draw_rect_stroke(rect, stroke),
    @display_list.RenderOp::draw_rounded_rect_fill(rrect, rad),
    @display_list.RenderOp::draw_rounded_rect_stroke(rrect, stroke),
    @display_list.RenderOp::draw_box_shadow(rrect, shadow),
    @display_list.RenderOp::draw_path_fill(path, lin),
    @display_list.RenderOp::draw_path_stroke(path, stroke),
    @display_list.RenderOp::draw_text_run(
      @primitive.ShapedTextId::from_raw(9),
      rect,
      @primitive.TextRunVisual::new(
        c1,
        decoration=@primitive.TextDecoration::Underline,
        decoration_color=Some(c2),
        decoration_thickness=1.5,
      ),
      baseline=Some(12.0),
    ),
    @display_list.RenderOp::draw_image(
      @primitive.ImageId::from_raw(3),
      rect,
      source_rect=Some(@math.Rect::new(0.0, 0.0, 32.0, 16.0)),
      fit=@primitive.ImageFit::Cover,
      radii=@math.CornerRadii::uniform(4.0),
    ),
    @display_list.RenderOp::pop_opacity_layer(),
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_clip(),
    @display_list.RenderOp::pop_transform(),
  ]
  let full_frame = @display_list.DisplayFrame::from_parts(
    [@math.Rect::new(0.0, 0.0, 200.0, 100.0)],
    ops,
    pixel_snapped=true,
  )
  let small_frame = @display_list.DisplayFrame::from_parts(
    [@math.Rect::new(2.0, 2.0, 8.0, 8.0)],
    [
      @display_list.RenderOp::draw_rect_fill(
        @math.Rect::new(2.0, 2.0, 8.0, 8.0),
        @primitive.Paint::None,
      ),
    ],
  )
  let empty_frame = @display_list.DisplayFrame::empty()

  // Encoder starting with capacity=0 grows cleanly and matches encode_frame byte-for-byte.
  let enc = @display_list.WireEncoder::new(capacity=0)
  let view_full = enc.encode_view(full_frame)
  let expected_full = @display_list.encode_frame(full_frame)
  assert_eq(enc.last_byte_length(), expected_full.length())
  assert_eq(Bytes::from_array(view_full), expected_full)

  // Non-zero offsets (odd 7, odd 13, aligned 24) decode and validate identically.
  let offsets = [0, 7, 13, 24]
  for i = 0; i < offsets.length(); i = i + 1 {
    let off = offsets[i]
    let (_env, sub) = wrap_envelope(expected_full, off, 11 + i)
    assert_eq(@display_list.decode_frame_view(sub), Ok(full_frame))
    assert_eq(
      @display_list.validate_frame_view(sub),
      Ok(full_frame.op_count()),
    )
  }

  // Multi-frame reuse: full -> small -> empty -> full without residue; encode() stays immutable.
  let snap_full = enc.encode(full_frame)
  let view_small = enc.encode_view(small_frame)
  let expected_small = @display_list.encode_frame(small_frame)
  assert_eq(enc.last_byte_length(), expected_small.length())
  assert_eq(Bytes::from_array(view_small), expected_small)
  assert_eq(
    @display_list.validate_frame_view(expected_small[:]),
    Ok(small_frame.op_count()),
  )

  let view_empty = enc.encode_view(empty_frame)
  assert_eq(enc.last_byte_length(), @display_list.WIRE_HEADER_BYTES)
  let expected_empty = @display_list.encode_frame(empty_frame)
  assert_eq(Bytes::from_array(view_empty), expected_empty)
  let (_env_e, sub_e) = wrap_envelope(expected_empty, 13, 5)
  assert_eq(@display_list.decode_frame_view(sub_e), Ok(empty_frame))
  assert_eq(@display_list.validate_frame_view(sub_e), Ok(0))

  // Earlier immutable Bytes snapshot is completely unaffected by subsequent encode_view calls.
  assert_eq(snap_full, expected_full)
  assert_eq(@display_list.decode_frame(snap_full), Ok(full_frame))

  enc.reset()
  assert_eq(enc.last_byte_length(), 0)
  let view_full2 = enc.encode_view(full_frame)
  assert_eq(Bytes::from_array(view_full2), expected_full)
}

///|
test "validate_frame_view and decode_frame_view 100% agree across all 17 opcodes and malformed mutations" {
  let nan_bits : UInt64 = 0x7FF8_0000_0000_0000UL
  let pos_inf_bits : UInt64 = 0x7FF0_0000_0000_0000UL
  let neg_inf_bits : UInt64 = 0xFFF0_0000_0000_0000UL

  // 1) Header mutations including explicit "LCUS" (0x5355434CU) magic rejection.
  let base = @display_list.encode_frame(@display_list.DisplayFrame::empty())
  assert_view_and_validator_reject_eq(b"", @display_list.WireError::TruncatedHeader)
  assert_view_and_validator_reject_eq(
    Bytes::make(23, b'\x00'),
    @display_list.WireError::TruncatedHeader,
  )
  assert_view_and_validator_reject_eq(
    patch_u32_le(base, 0, 0x5355434CU),
    @display_list.WireError::InvalidMagic(0x5355434CU),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(base, 4, 2),
    @display_list.WireError::UnsupportedVersion(2),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(base, 8, -1),
    @display_list.WireError::NegativeCount(-1),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(base, 12, -2),
    @display_list.WireError::NegativeCount(-2),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(base, 20, 2),
    @display_list.WireError::InvalidFlags(2),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(append_zero_bytes(base, 4), 16, 28),
    @display_list.WireError::UnalignedLength(28),
  )
  assert_view_and_validator_reject_eq(
    append_zero_bytes(base, 8),
    @display_list.WireError::LengthMismatch(expected=24, actual=32),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(append_zero_bytes(base, 8), 16, 32),
    @display_list.WireError::TrailingBytes(offset=24),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(base, 8, 0x10000000),
    @display_list.WireError::TruncatedPayload(offset=24),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(base, 12, 0x10000000),
    @display_list.WireError::TruncatedPayload(offset=24),
  )

  // 2) Damage rect mutations.
  let dmg = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts(
      [@math.Rect::new(0.0, 0.0, 10.0, 10.0)],
      [],
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_u64_le(dmg, 24, nan_bits),
    @display_list.WireError::NonFiniteFloat(offset=24),
  )
  assert_view_and_validator_reject_eq(
    patch_u64_le(dmg, 32, pos_inf_bits),
    @display_list.WireError::NonFiniteFloat(offset=32),
  )
  assert_view_and_validator_reject_eq(
    patch_u64_le(dmg, 40, neg_inf_bits),
    @display_list.WireError::NonFiniteFloat(offset=40),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(dmg, 40, 0.0),
    @display_list.WireError::InvalidValue(offset=24),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(patch_double_le(dmg, 24, 1.0e308), 40, 1.0e308),
    @display_list.WireError::InvalidValue(offset=24),
  )

  // 3) Fixed record length mismatch & field mutations across ALL fixed opcodes (1, 2, 3, 4, 6, 7, 8, 13, 16, 17).
  let rect = @math.Rect::new(1.0, 2.0, 20.0, 10.0)
  let rrect = @math.RoundedRect::uniform(rect, 3.0)
  let path = sample_bezier_path(@primitive.FillRule::NonZero)
  let stroke = @primitive.StrokeStyle::solid(2.0, @math.Color::black())

  let op1 = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_transform(@math.Transform2D::identity()),
      @display_list.RenderOp::pop_transform(),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op1, 24, 0),
    @display_list.WireError::UnknownOpcode(offset=24, opcode=0),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op1, 24, 18),
    @display_list.WireError::UnknownOpcode(offset=24, opcode=18),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op1, 28, 12),
    @display_list.WireError::UnalignedRecord(offset=24, record_bytes=12),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op1, 28, -8),
    @display_list.WireError::UnalignedRecord(offset=24, record_bytes=-8),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op1, 28, 48),
    @display_list.WireError::RecordLengthMismatch(
      offset=24,
      expected=56,
      actual=48,
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_u64_le(op1, 32, nan_bits),
    @display_list.WireError::NonFiniteFloat(offset=32),
  )
  // PopTransform fixed length mismatch (offset 80: header 8 -> inflated to 16).
  let op2_bad = patch_i32_le(
    patch_i32_le(append_zero_bytes(op1, 8), 16, op1.length() + 8),
    84,
    16,
  )
  assert_view_and_validator_reject_eq(
    op2_bad,
    @display_list.WireError::RecordLengthMismatch(
      offset=80,
      expected=8,
      actual=16,
    ),
  )

  let op3 = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_clip_rect(rect),
      @display_list.RenderOp::pop_clip(),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op3, 28, 32),
    @display_list.WireError::RecordLengthMismatch(
      offset=24,
      expected=40,
      actual=32,
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op3, 48, 0.0),
    @display_list.WireError::InvalidValue(offset=32),
  )
  // PopClip fixed length mismatch at offset 64.
  let op6_bad = patch_i32_le(
    patch_i32_le(append_zero_bytes(op3, 8), 16, op3.length() + 8),
    68,
    16,
  )
  assert_view_and_validator_reject_eq(
    op6_bad,
    @display_list.WireError::RecordLengthMismatch(
      offset=64,
      expected=8,
      actual=16,
    ),
  )

  let op4 = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_clip_rounded_rect(rrect),
      @display_list.RenderOp::pop_clip(),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op4, 28, 96),
    @display_list.WireError::RecordLengthMismatch(
      offset=24,
      expected=104,
      actual=96,
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op4, 64, -1.0),
    @display_list.WireError::InvalidValue(offset=64),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op4, 72, 0.0),
    @display_list.WireError::InvalidValue(offset=64),
  )
  let empty_rrect_nonzero = patch_double_le(
    patch_double_le(
      patch_double_le(patch_double_le(op4, 32, 0.0), 40, 0.0),
      48,
      0.0,
    ),
    56,
    0.0,
  )
  assert_view_and_validator_reject_eq(
    empty_rrect_nonzero,
    @display_list.WireError::InvalidValue(offset=32),
  )

  let op7 = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_opacity_layer(0.5, rect),
      @display_list.RenderOp::pop_opacity_layer(),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op7, 28, 48),
    @display_list.WireError::RecordLengthMismatch(
      offset=24,
      expected=56,
      actual=48,
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op7, 32, 1.5),
    @display_list.WireError::InvalidValue(offset=32),
  )
  assert_view_and_validator_reject_eq(
    patch_u64_le(op7, 32, nan_bits),
    @display_list.WireError::NonFiniteFloat(offset=32),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op7, 72, 10),
    @display_list.WireError::InvalidEnumTag(offset=72, tag=10),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op7, 76, 1),
    @display_list.WireError::NonZeroPadding(offset=76),
  )
  // PopOpacityLayer fixed length mismatch at offset 80.
  let op8_bad = patch_i32_le(
    patch_i32_le(append_zero_bytes(op7, 8), 16, op7.length() + 8),
    84,
    16,
  )
  assert_view_and_validator_reject_eq(
    op8_bad,
    @display_list.WireError::RecordLengthMismatch(
      offset=80,
      expected=8,
      actual=16,
    ),
  )

  let op13 = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_box_shadow(
        rrect,
        @primitive.BoxShadow::new(
          @math.Vec2::zero(),
          4.0,
          0.0,
          @math.Color::black(),
        ),
      ),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op13, 28, 168),
    @display_list.WireError::RecordLengthMismatch(
      offset=24,
      expected=176,
      actual=168,
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op13, 144, -0.5),
    @display_list.WireError::InvalidValue(offset=144),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op13, 192, 2),
    @display_list.WireError::InvalidEnumTag(offset=192, tag=2),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op13, 196, 1),
    @display_list.WireError::NonZeroPadding(offset=196),
  )

  let op16 = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_text_run(
        @primitive.ShapedTextId::from_raw(2),
        rect,
        @primitive.TextRunVisual::new(@math.Color::black()),
      ),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op16, 28, 128),
    @display_list.WireError::RecordLengthMismatch(
      offset=24,
      expected=136,
      actual=128,
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op16, 32, -1),
    @display_list.WireError::InvalidValue(offset=32),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op16, 36, 2),
    @display_list.WireError::InvalidEnumTag(offset=36, tag=2),
  )
  assert_view_and_validator_reject_eq(
    patch_u64_le(op16, 40, nan_bits),
    @display_list.WireError::NonFiniteFloat(offset=40),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op16, 112, 4),
    @display_list.WireError::InvalidEnumTag(offset=112, tag=4),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op16, 116, 2),
    @display_list.WireError::InvalidEnumTag(offset=116, tag=2),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op16, 152, -1.0),
    @display_list.WireError::InvalidValue(offset=152),
  )

  let op17 = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_image(
        @primitive.ImageId::from_raw(5),
        rect,
      ),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op17, 28, 144),
    @display_list.WireError::RecordLengthMismatch(
      offset=24,
      expected=152,
      actual=144,
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op17, 32, -1),
    @display_list.WireError::InvalidValue(offset=32),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op17, 36, 5),
    @display_list.WireError::InvalidEnumTag(offset=36, tag=5),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op17, 40, 2),
    @display_list.WireError::InvalidEnumTag(offset=40, tag=2),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op17, 44, 1),
    @display_list.WireError::NonZeroPadding(offset=44),
  )

  // 4) Variable-length record mismatch & field mutations across ALL variable opcodes (5, 9, 10, 11, 12, 14, 15).
  let var_ops : Array[@display_list.RenderOp] = [
    @display_list.RenderOp::draw_rect_fill(rect, @primitive.Paint::None),
    @display_list.RenderOp::draw_rect_stroke(rect, stroke),
    @display_list.RenderOp::draw_rounded_rect_fill(rrect, @primitive.Paint::None),
    @display_list.RenderOp::draw_rounded_rect_stroke(rrect, stroke),
    @display_list.RenderOp::draw_path_fill(path, @primitive.Paint::None),
    @display_list.RenderOp::draw_path_stroke(path, stroke),
  ]
  for i = 0; i < var_ops.length(); i = i + 1 {
    let raw = @display_list.encode_frame(
      @display_list.DisplayFrame::from_parts([], [var_ops[i]]),
    )
    let expected_rec = raw.length() - 24
    let inflated = inflate_single_op_record(raw, 8)
    assert_view_and_validator_reject_eq(
      inflated,
      @display_list.WireError::RecordLengthMismatch(
        offset=24,
        expected=expected_rec,
        actual=expected_rec + 8,
      ),
    )
  }
  // Opcode 5 (PushClipPath) inflated record + invalid FillRule / PathCommand / cmd pad.
  let op5_raw = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_clip_path(path),
      @display_list.RenderOp::pop_clip(),
    ]),
  )
  let op5_only = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::push_clip_path(path),
    ]),
  )
  let op5_rec = op5_only.length() - 24
  assert_view_and_validator_reject_eq(
    inflate_single_op_record(op5_only, 8),
    @display_list.WireError::RecordLengthMismatch(
      offset=24,
      expected=op5_rec,
      actual=op5_rec + 8,
    ),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op5_raw, 32, 2),
    @display_list.WireError::InvalidEnumTag(offset=32, tag=2),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op5_raw, 36, -1),
    @display_list.WireError::NegativeCount(-1),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op5_raw, 40, 5),
    @display_list.WireError::InvalidEnumTag(offset=40, tag=5),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op5_raw, 44, 1),
    @display_list.WireError::NonZeroPadding(offset=44),
  )

  // Paint, Stroke, GradientStop & Color mutations.
  let op9_rad = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_fill(
        rect,
        @primitive.Paint::radial_gradient(@math.Vec2::new(1.0, 2.0), 5.0, [
          @primitive.GradientStop::new(0.5, @math.Color::white()),
        ]),
      ),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op9_rad, 64, 4),
    @display_list.WireError::InvalidEnumTag(offset=64, tag=4),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op9_rad, 68, -1),
    @display_list.WireError::NegativeCount(-1),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op9_rad, 88, -0.1),
    @display_list.WireError::InvalidValue(offset=88),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op9_rad, 96, 1.2),
    @display_list.WireError::InvalidValue(offset=96),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op9_rad, 104, 1.1),
    @display_list.WireError::InvalidValue(offset=104),
  )

  let op10 = @display_list.encode_frame(
    @display_list.DisplayFrame::from_parts([], [
      @display_list.RenderOp::draw_rect_stroke(rect, stroke),
    ]),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op10, 64, -1.0),
    @display_list.WireError::InvalidValue(offset=64),
  )
  assert_view_and_validator_reject_eq(
    patch_double_le(op10, 72, 0.99),
    @display_list.WireError::InvalidValue(offset=72),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op10, 80, 3),
    @display_list.WireError::InvalidEnumTag(offset=80, tag=3),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op10, 84, 3),
    @display_list.WireError::InvalidEnumTag(offset=84, tag=3),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op10, 88, 3),
    @display_list.WireError::InvalidEnumTag(offset=88, tag=3),
  )
  assert_view_and_validator_reject_eq(
    patch_i32_le(op10, 92, 1),
    @display_list.WireError::NonZeroPadding(offset=92),
  )

  // 5) Exhaustive prefix truncation sweep on non-zero offset BytesView.
  let sweep_frame = @display_list.DisplayFrame::from_parts(
    [@math.Rect::new(0.0, 0.0, 100.0, 100.0)],
    [
      @display_list.RenderOp::push_transform(@math.Transform2D::identity()),
      @display_list.RenderOp::draw_path_fill(
        path,
        @primitive.Paint::solid(@math.Color::black()),
      ),
      @display_list.RenderOp::pop_transform(),
    ],
  )
  let sweep_full = @display_list.encode_frame(sweep_frame)
  for cut = 0; cut < sweep_full.length(); cut = cut + 1 {
    let prefix = truncate_bytes(sweep_full, cut)
    let (_env, sub) = wrap_envelope(prefix, 9, 7)
    assert_true(@display_list.decode_frame_view(sub) is Err(_))
    assert_true(@display_list.validate_frame_view(sub) is Err(_))
    if cut >= 24 && cut % 8 == 0 {
      let patched = patch_i32_le(prefix, 16, cut)
      let (_env2, sub2) = wrap_envelope(patched, 9, 7)
      assert_true(@display_list.decode_frame_view(sub2) is Err(_))
      assert_true(@display_list.validate_frame_view(sub2) is Err(_))
    }
  }
}

///|
fn push_op_for_level(level : Int32, phase : Int32) -> @display_list.RenderOp {
  let rect = @math.Rect::new(0.0, 0.0, 16.0, 16.0)
  match (level + phase) % 3 {
    0 => @display_list.RenderOp::push_transform(@math.Transform2D::identity())
    1 =>
      match level % 3 {
        0 => @display_list.RenderOp::push_clip_rect(rect)
        1 =>
          @display_list.RenderOp::push_clip_rounded_rect(
            @math.RoundedRect::uniform(rect, 2.0),
          )
        _ =>
          @display_list.RenderOp::push_clip_path(
            @primitive.VectorPath::empty(),
          )
      }
    _ => @display_list.RenderOp::push_opacity_layer(0.5, rect)
  }
}

///|
fn pop_op_for_level(level : Int32, phase : Int32) -> @display_list.RenderOp {
  match (level + phase) % 3 {
    0 => @display_list.RenderOp::pop_transform()
    1 => @display_list.RenderOp::pop_clip()
    _ => @display_list.RenderOp::pop_opacity_layer()
  }
}

///|
fn stack_kind_for_level(level : Int32, phase : Int32) -> @display_list.StackKind {
  match (level + phase) % 3 {
    0 => @display_list.StackKind::Transform
    1 => @display_list.StackKind::Clip
    _ => @display_list.StackKind::OpacityLayer
  }
}

///|
test "validate_frame_view LIFO stack balance across depths 1/32/63/64/65/80, reuse wave, and errors" {
  // 1) Balanced mixed-kind nesting across register boundaries (lo: 0..31, hi: 32..63, overflow: 64..79).
  let depths = [1, 32, 63, 64, 65, 80]
  for d_idx = 0; d_idx < depths.length(); d_idx = d_idx + 1 {
    let depth = depths[d_idx]
    let ops : Array[@display_list.RenderOp] = []
    for lv = 0; lv < depth; lv = lv + 1 {
      ops.push(push_op_for_level(lv, 0))
    }
    for lv = depth - 1; lv >= 0; lv = lv - 1 {
      ops.push(pop_op_for_level(lv, 0))
    }
    let frame = @display_list.DisplayFrame::from_parts([], ops)
    let bytes = @display_list.encode_frame(frame)
    let (_env, sub) = wrap_envelope(bytes, 11, 13)
    assert_eq(@display_list.decode_frame_view(sub), Ok(frame))
    assert_eq(@display_list.validate_frame_view(sub), Ok(ops.length()))
  }

  // 2) Push-pop-push wave across all 80 levels with rotated StackKinds to verify zero stale bit pollution.
  let wave_ops : Array[@display_list.RenderOp] = []
  for lv = 0; lv < 80; lv = lv + 1 {
    wave_ops.push(push_op_for_level(lv, 0))
  }
  for lv = 79; lv >= 10; lv = lv - 1 {
    wave_ops.push(pop_op_for_level(lv, 0))
  }
  for lv = 10; lv < 80; lv = lv + 1 {
    wave_ops.push(push_op_for_level(lv, 1))
  }
  for lv = 79; lv >= 10; lv = lv - 1 {
    wave_ops.push(pop_op_for_level(lv, 1))
  }
  for lv = 9; lv >= 0; lv = lv - 1 {
    wave_ops.push(pop_op_for_level(lv, 0))
  }
  let wave_frame = @display_list.DisplayFrame::from_parts([], wave_ops)
  let wave_bytes = @display_list.encode_frame(wave_frame)
  assert_eq(@display_list.decode_frame_view(wave_bytes[:]), Ok(wave_frame))
  assert_eq(
    @display_list.validate_frame_view(wave_bytes[:]),
    Ok(wave_ops.length()),
  )

  // 3) Underflow for all 3 pop kinds.
  assert_view_and_validator_reject_eq(
    @display_list.encode_frame(
      @display_list.DisplayFrame::from_parts([], [
        @display_list.RenderOp::pop_transform(),
      ]),
    ),
    @display_list.WireError::UnbalancedStack(
      @display_list.StackBalanceError::Underflow(
        op_index=0,
        found=@display_list.StackKind::Transform,
      ),
    ),
  )
  assert_view_and_validator_reject_eq(
    @display_list.encode_frame(
      @display_list.DisplayFrame::from_parts([], [
        @display_list.RenderOp::pop_clip(),
      ]),
    ),
    @display_list.WireError::UnbalancedStack(
      @display_list.StackBalanceError::Underflow(
        op_index=0,
        found=@display_list.StackKind::Clip,
      ),
    ),
  )
  assert_view_and_validator_reject_eq(
    @display_list.encode_frame(
      @display_list.DisplayFrame::from_parts([], [
        @display_list.RenderOp::pop_opacity_layer(),
      ]),
    ),
    @display_list.WireError::UnbalancedStack(
      @display_list.StackBalanceError::Underflow(
        op_index=0,
        found=@display_list.StackKind::OpacityLayer,
      ),
    ),
  )

  // 4) Cross-nested mismatch at depth 2, depth 33 (lo->hi), depth 65 (hi->overflow), and depth 80.
  let mismatch_depths = [2, 33, 65, 80]
  for m_idx = 0; m_idx < mismatch_depths.length(); m_idx = m_idx + 1 {
    let depth = mismatch_depths[m_idx]
    let ops : Array[@display_list.RenderOp] = []
    for lv = 0; lv < depth; lv = lv + 1 {
      ops.push(push_op_for_level(lv, 0))
    }
    // Emit wrong pop kind for the top level (phase=1 instead of phase=0).
    let top_lv = depth - 1
    ops.push(pop_op_for_level(top_lv, 1))
    let bytes = @display_list.encode_frame(
      @display_list.DisplayFrame::from_parts([], ops),
    )
    assert_view_and_validator_reject_eq(
      bytes,
      @display_list.WireError::UnbalancedStack(
        @display_list.StackBalanceError::MismatchedPop(
          op_index=depth,
          expected=stack_kind_for_level(top_lv, 0),
          found=stack_kind_for_level(top_lv, 1),
        ),
      ),
    )
  }

  // 5) Unclosed stack at depths 1, 33, 64, and 80 (exact remaining array equality).
  let unclosed_depths = [1, 33, 64, 80]
  for u_idx = 0; u_idx < unclosed_depths.length(); u_idx = u_idx + 1 {
    let depth = unclosed_depths[u_idx]
    let ops : Array[@display_list.RenderOp] = []
    let expected_rem : Array[@display_list.StackKind] = []
    for lv = 0; lv < depth; lv = lv + 1 {
      ops.push(push_op_for_level(lv, 0))
      expected_rem.push(stack_kind_for_level(lv, 0))
    }
    let bytes = @display_list.encode_frame(
      @display_list.DisplayFrame::from_parts([], ops),
    )
    assert_view_and_validator_reject_eq(
      bytes,
      @display_list.WireError::UnbalancedStack(
        @display_list.StackBalanceError::Unclosed(remaining=expected_rem),
      ),
    )
  }
}
