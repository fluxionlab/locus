///|
test "downstream Q-07 Desktop 120Hz VSync 4K dual-corner damage, RxList, ShapedTextId, wire codec and zero-leak cleanup" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let viewport = @math.Rect::new(0.0, 0.0, 3840.0, 2160.0)
  let scene = @scene.SceneGraph::new(
    rt,
    damage_config=@spatial.DamageConfig::default().with_max_rects(16),
  )
  let root = scene.root()
  let encoder = @display_list.WireEncoder::new(capacity=4096)

  // Top-left status indicator bound to a reactive Atom inside OwnerScope.
  let top_left_color = scope.with_scope(fn() {
    @delta.atom(rt, @math.Color::from_rgb8(40, 200, 120))
  })
  let status_dot = scene.create_node(
    rect=@math.Rect::new(16.0, 16.0, 24.0, 24.0),
    scope~,
  )
  assert_true(
    scene.bind_visual(
      status_dot,
      fn() {
        @primitive.NodeVisual::from_box(
          @primitive.BoxVisual::solid(
            top_left_color.get(),
            radii=@math.CornerRadii::uniform(12.0),
          ),
        )
      },
      scope~,
    ),
  )
  assert_true(scene.append_child(root, status_dot))

  // Bottom-right clock badge with ShapedTextId + first_baseline.
  let clock_x = scope.with_scope(fn() { @delta.atom(rt, 3700.0) })
  let clock_label = scene.create_node(
    visual=@primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(
        @math.Color::white(),
        decoration=@primitive.TextDecoration::Underline,
        decoration_thickness=1.0,
      ),
    ),
    scope~,
  )
  let clock_text_id = @primitive.ShapedTextId::from_raw(9001)
  assert_true(
    scene.apply_layout(
      clock_label,
      @math.Rect::new(3700.0, 2110.0, 120.0, 28.0),
      first_baseline=Some(21.5),
      shaped_text=clock_text_id,
    ),
  )
  assert_true(
    scene.bind_rect(
      clock_label,
      fn() { @math.Rect::new(clock_x.get(), 2110.0, 120.0, 28.0) },
      scope~,
    ),
  )
  assert_true(scene.append_child(root, clock_label))

  // Center 500-item reactive list panel completely disjoint from the two 4K corners.
  let list_panel = scene.create_node(
    visual=@primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 1200.0, 1200.0)),
    ),
    rect=@math.Rect::new(1000.0, 400.0, 1200.0, 1200.0),
    scope~,
  )
  assert_true(scene.append_child(root, list_panel))

  let initial_items : Array[@math.SceneNodeId] = []
  for i = 0; i < 500; i = i + 1 {
    let row = scene.create_node(
      visual=@primitive.NodeVisual::from_box(
        @primitive.BoxVisual::solid(@math.Color::from_rgb8(30, 34, 44)),
      ),
      rect=@math.Rect::new(8.0, i.to_double() * 24.0, 1184.0, 20.0),
      scope~,
    )
    initial_items.push(row)
  }
  let rx_rows = scope.with_scope(fn() { @delta.rx_list(rt, initial_items) })
  assert_true(scene.bind_children_list(list_panel, rx_rows, scope~))

  // Frame 1: Initial full-tree build + wire encode + decode round-trip.
  // list_panel clips to 1200px height (~50 visible 24px rows), so ~450 off-clip
  // rows are pruned even on the initial frame.
  let dmg1 = scene.flush_frame(viewport~)
  assert_true(dmg1.length() > 0)
  let (frame1, stats1) = @display_list.build_display_list_with_stats(
    scene,
    dmg1,
    config=@display_list.DisplayListConfig::with_pixel_snap(2.0),
  )
  assert_true(frame1.is_stack_balanced())
  assert_true(frame1.op_count() >= 100)
  assert_true(stats1.visited_nodes() >= 50)
  assert_true(stats1.culled_subtrees() >= 400)
  let wire1 = encoder.encode(frame1)
  assert_eq(wire1.length() % 8, 0)
  assert_eq(@display_list.decode_frame(wire1), Ok(frame1))

  // Frame 2: Static idle VSync tick -> O(1) 0 ops, 0 visited nodes, 24-byte wire frame.
  let dmg2 = scene.flush_frame(viewport~)
  assert_eq(dmg2.length(), 0)
  let (frame2, stats2) = @display_list.build_display_list_with_stats(
    scene,
    dmg2,
    config=@display_list.DisplayListConfig::with_pixel_snap(2.0),
  )
  assert_eq(frame2, @display_list.DisplayFrame::empty())
  assert_eq(stats2, @display_list.BuildStats::zero())
  let wire2 = encoder.encode(frame2)
  assert_eq(wire2.length(), 24)
  assert_eq(@display_list.decode_frame(wire2), Ok(frame2))

  // Frame 3: Concurrent micro-updates at opposite 4K corners -> 2 disjoint damage rects,
  // 500-item center panel pruned in O(1), wire round-trip lossless.
  @delta.batch(rt, fn() {
    top_left_color.set(@math.Color::from_rgb8(240, 80, 60))
    clock_x.set(3696.0)
  })
  let dmg3 = scene.flush_frame(viewport~)
  assert_eq(dmg3.length(), 2)
  let (frame3, stats3) = @display_list.build_display_list_with_stats(
    scene,
    dmg3,
    config=@display_list.DisplayListConfig::with_pixel_snap(2.0),
  )
  assert_true(frame3.is_stack_balanced())
  assert_eq(frame3.damage_rect_count(), 2)
  // Root + status_dot + clock_label visited; 500-item list_panel pruned!
  assert_true(stats3.visited_nodes() <= 4)
  assert_true(stats3.culled_subtrees() >= 1)

  // Verify the text run op preserves exact ShapedTextId and baseline after wire round-trip.
  let wire3 = encoder.encode(frame3)
  match @display_list.inspect_wire_layout(wire3) {
    Ok((hdr, spans)) => {
      assert_eq(hdr.damage_count(), 2)
      assert_eq(hdr.command_count(), frame3.op_count())
      assert_true(hdr.is_pixel_snapped())
      for i = 0; i < spans.length(); i = i + 1 {
        assert_true(spans[i].is_aligned())
      }
    }
    Err(_) => fail("inspect_wire_layout failed on frame3")
  }
  match @display_list.decode_frame(wire3) {
    Ok(decoded3) => {
      assert_eq(decoded3, frame3)
      let mut found_clock = false
      for i = 0; i < decoded3.op_count(); i = i + 1 {
        match decoded3.op_at(i) {
          Some(@display_list.RenderOp::DrawTextRun(shaped_text~, baseline~, ..)) =>
            if shaped_text == clock_text_id && baseline == Some(21.5) {
              found_clock = true
            }
          _ => ()
        }
      }
      assert_true(found_clock)
    }
    Err(_) => fail("decode_frame failed on frame3")
  }

  // Frame 4: Remove clock_label -> tombstone damage rect covers old area & retires ShapedTextId.
  assert_true(scene.remove_node(clock_label))
  let retired = scene.drain_retired_shaped_texts()
  assert_eq(retired, [clock_text_id])
  let dmg4 = scene.flush_frame(viewport~)
  assert_true(dmg4.length() > 0)
  let (frame4, _) = @display_list.build_display_list_with_stats(scene, dmg4)
  assert_eq(frame4.op_count(), 0)
  assert_true(frame4.damage_rect_count() > 0)
  let wire4 = encoder.encode(frame4)
  assert_eq(@display_list.decode_frame(wire4), Ok(frame4))

  // Dispose scene & owner scope -> verify zero Perceus / @delta leaks.
  scope.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "downstream Q-07 Web/Mobile 1e7 px canvas, rounded clip, Bezier path, shadow displacement and zero-serialization read" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  // Embedded canvas viewport clipped to a rounded rectangle, scrolled to 1e7 px.
  let scroll_y = scope.with_scope(fn() { @delta.atom(rt, 10000000.0) })
  let canvas = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::new(
        fill=@primitive.Paint::solid(@math.Color::from_rgb8(18, 22, 28)),
        radii=@math.CornerRadii::uniform(20.0),
      ),
      clip=@primitive.ClipShape::rounded_rect(
        @math.RoundedRect::uniform(
          @math.Rect::new(0.0, 0.0, 800.0, 600.0),
          20.0,
        ),
      ),
    ),
    rect=@math.Rect::new(50.0, 40.0, 800.0, 600.0),
    scope~,
  )
  assert_true(
    scene.bind_scroll_offset(
      canvas,
      fn() { @math.Vec2::new(0.0, scroll_y.get()) },
      scope~,
    ),
  )
  assert_true(scene.append_child(root, canvas))

  // Vector Bezier shape placed near y = 1e7 + 120 so it lands inside the viewport.
  let pb = @primitive.VectorPathBuilder::new(
    fill_rule=@primitive.FillRule::EvenOdd,
  )
  pb.move_to(@math.Vec2::new(0.0, 40.0))
  pb.quad_to(@math.Vec2::new(40.0, 0.0), @math.Vec2::new(80.0, 40.0))
  pb.cubic_to(
    @math.Vec2::new(110.0, 70.0),
    @math.Vec2::new(20.0, 90.0),
    @math.Vec2::new(0.0, 40.0),
  )
  pb.close()
  let curve = pb.build()

  let path_node = scene.create_node(
    visual=@primitive.NodeVisual::from_path(
      @primitive.PathVisual::new(
        curve,
        fill=@primitive.Paint::linear_gradient(
          @math.Vec2::new(0.0, 0.0),
          @math.Vec2::new(100.0, 80.0),
          [
            @primitive.GradientStop::new(
              0.0,
              @math.Color::from_rgb8(0, 210, 255),
            ),
            @primitive.GradientStop::new(
              1.0,
              @math.Color::from_rgb8(90, 90, 255),
            ),
          ],
        ),
        stroke=Some(
          @primitive.StrokeStyle::solid(
            2.0,
            @math.Color::white(),
            cap=@primitive.StrokeCap::Round,
            join=@primitive.StrokeJoin::Round,
          ),
        ),
      ),
    ),
    rect=@math.Rect::new(100.0, 10000120.25, 120.0, 90.0),
    scope~,
  )
  assert_true(scene.append_child(canvas, path_node))

  // Draggable card with large drop shadow whose displacement must leave zero ghost trails.
  let card_x = scope.with_scope(fn() { @delta.atom(rt, 260.0) })
  let shadow_card = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::new(
        fill=@primitive.Paint::solid(@math.Color::from_rgb8(255, 255, 255)),
        radii=@math.CornerRadii::uniform(16.0),
        shadows=[
          @primitive.BoxShadow::new(
            @math.Vec2::new(10.0, 14.0),
            20.0,
            4.0,
            @math.Color::from_rgba(0.0, 0.0, 0.0, 0.45),
          ),
        ],
      ),
    ),
    scope~,
  )
  assert_true(
    scene.bind_rect(
      shadow_card,
      fn() { @math.Rect::new(card_x.get(), 10000180.5, 160.0, 100.0) },
      scope~,
    ),
  )
  assert_true(scene.append_child(canvas, shadow_card))

  // Offscreen sibling far away at y = 0 (must be pruned when canvas is scrolled to 1e7).
  let far_away = scene.create_node(
    visual=@primitive.NodeVisual::from_box(
      @primitive.BoxVisual::solid(@math.Color::from_rgb8(200, 50, 50)),
    ),
    rect=@math.Rect::new(10.0, 10.0, 60.0, 60.0),
    scope~,
  )
  assert_true(scene.append_child(canvas, far_away))

  let viewport = @math.Rect::new(0.0, 0.0, 1000.0, 800.0)
  let dmg_init = scene.flush_frame(viewport~)
  let frame_init = @display_list.build_display_list(
    scene,
    dmg_init,
    config=@display_list.DisplayListConfig::with_pixel_snap(2.0),
  )
  assert_true(frame_init.is_stack_balanced())
  assert_true(frame_init.is_pixel_snapped())

  // Zero-serialization structured inspection (JS / Wasm-GC consumption path).
  let mut saw_rounded_clip = false
  let mut saw_path_fill = false
  let mut saw_path_stroke = false
  let mut saw_box_shadow = false
  let mut saw_large_scroll = false
  for i = 0; i < frame_init.op_count(); i = i + 1 {
    match frame_init.op_at(i) {
      Some(@display_list.RenderOp::PushClipRoundedRect(_)) =>
        saw_rounded_clip = true
      Some(@display_list.RenderOp::DrawPathFill(_, _)) => saw_path_fill = true
      Some(@display_list.RenderOp::DrawPathStroke(_, _)) =>
        saw_path_stroke = true
      Some(@display_list.RenderOp::DrawBoxShadow(_, _)) => saw_box_shadow = true
      Some(@display_list.RenderOp::PushTransform(t)) =>
        if t.ty() == -10000000.0 {
          saw_large_scroll = true
        }
      _ => ()
    }
  }
  assert_true(saw_rounded_clip)
  assert_true(saw_path_fill)
  assert_true(saw_path_stroke)
  assert_true(saw_box_shadow)
  assert_true(saw_large_scroll)
  assert_eq(
    @display_list.decode_frame(@display_list.encode_frame(frame_init)),
    Ok(frame_init),
  )

  // Move the shadowed card to the right; damage must cover both old and new shadow ink bounds.
  let old_aabb = scene.rendered_world_aabb(shadow_card).unwrap()
  card_x.set(420.0)
  let dmg_move = scene.flush_frame(viewport~)
  let new_aabb = scene.rendered_world_aabb(shadow_card).unwrap()
  let mut covers_old = false
  let mut covers_new = false
  for i = 0; i < dmg_move.length(); i = i + 1 {
    if dmg_move[i].contains_rect(old_aabb.intersection(viewport)) {
      covers_old = true
    }
    if dmg_move[i].contains_rect(new_aabb.intersection(viewport)) {
      covers_new = true
    }
  }
  assert_true(covers_old)
  assert_true(covers_new)

  let (frame_move, stats_move) = @display_list.build_display_list_with_stats(
    scene,
    dmg_move,
    config=@display_list.DisplayListConfig::with_pixel_snap(2.0),
  )
  assert_true(frame_move.is_stack_balanced())
  assert_true(stats_move.culled_subtrees() >= 1)
  assert_eq(
    @display_list.decode_frame(@display_list.encode_frame(frame_move)),
    Ok(frame_move),
  )

  scope.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
