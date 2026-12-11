///|
/// Downstream black-box integration tests retiring R-04:
/// Exercises the exact public API patterns consumed by:
/// - Q-04 (`src/scene/`): `@delta` Eq short-circuit on `NodeVisual`, dual-matrix
///   world ink bounds with ancestor `ClipShape::local_aabb` intersection, and
///   single-source-of-truth `ShapedTextId` / `first_baseline` geometry slots +
///   retirement queue (strictly external to `TextRunVisual`).
/// - Q-05 (`src/input/`): inverse `W_self` clip gating (`RoundedRect` corner
///   cutoff & `VectorPath` clip), `PointerEvents` (`Auto`/`None`/`BoxNone`/`BoxOnly`)
///   routing, and narrow-phase `BoxVisual`/`PathVisual`/`ImageVisual` hit-testing.
/// - Q-06 (`src/display_list/`): exhaustive `VisualKind`, `Paint`, `ClipShape`,
///   `BlendMode`, `StrokeStyle`, `BoxShadow`, `VectorPath::commands` state-stack
///   command extraction with balanced push/pop and finite wire fields.

///|
priv struct MockSceneSlot {
  rect : @math.Rect
  mut scroll : @math.Vec2
  mut visual : @primitive.NodeVisual
  // Single source of truth for shaped text lives on the scene slot, NEVER on TextRunVisual.
  mut shaped_text : @primitive.ShapedTextId
  mut first_baseline : Double?
  mut rendered_world_aabb : @math.Rect
}

///|
fn MockSceneSlot::new(
  rect : @math.Rect,
  visual : @primitive.NodeVisual,
) -> MockSceneSlot {
  {
    rect,
    scroll: @math.Vec2::zero(),
    visual,
    shaped_text: @primitive.ShapedTextId::none(),
    first_baseline: None,
    rendered_world_aabb: @math.Rect::empty(),
  }
}

///|
test "Downstream Q-04 scene consumer: Eq short-circuit, world ink bounds with clip, and ShapedTextId retirement" {
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let black = @math.Color::black()

  // 1. @delta Eq short-circuit: identical NodeVisual values do not mark dirty
  let box_v1 = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(
      red,
      radii=@math.CornerRadii::uniform(8.0),
      stroke=Some(
        @primitive.StrokeStyle::solid(
          4.0,
          black,
          alignment=@primitive.StrokeAlignment::Outside,
        ),
      ),
      shadows=[
        @primitive.BoxShadow::new(@math.Vec2::new(4.0, 6.0), 3.0, 1.0, black),
      ],
    ),
  )
  let box_v2 = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(
      red,
      radii=@math.CornerRadii::uniform(8.0),
      stroke=Some(
        @primitive.StrokeStyle::solid(
          4.0,
          black,
          alignment=@primitive.StrokeAlignment::Outside,
        ),
      ),
      shadows=[
        @primitive.BoxShadow::new(@math.Vec2::new(4.0, 6.0), 3.0, 1.0, black),
      ],
    ),
  )
  assert_eq(box_v1, box_v2)
  assert_not_eq(box_v1, box_v2.with_opacity(0.5))

  // 2. Scrolled clipped container + shadowed child world ink bounds
  let container_rect = @math.Rect::new(100.0, 50.0, 200.0, 100.0)
  let container_local_clip = @math.Rect::from_origin_size(
    @math.Vec2::zero(),
    container_rect.size(),
  )
  let container = MockSceneSlot::new(
    container_rect,
    @primitive.NodeVisual::container(
      clip=@primitive.ClipShape::rounded_rect(
        @math.RoundedRect::uniform(container_local_clip, 12.0),
      ),
    ),
  )
  container.scroll = @math.Vec2::new(0.0, 20.0)

  let child = MockSceneSlot::new(
    @math.Rect::new(10.0, 15.0, 80.0, 40.0),
    box_v1,
  )

  let w_parent_self = @math.Transform2D::translate_vec(container.rect.origin())
  let w_parent_children = w_parent_self *
    @math.Transform2D::translate_vec(-container.scroll)
  let w_child_self = w_parent_children *
    @math.Transform2D::translate_vec(child.rect.origin())

  // Ancestor effective clip world AABB via ClipShape::local_aabb()
  let parent_world_clip = match container.visual.clip().local_aabb() {
    Some(local_clip) => w_parent_self.transform_rect_aabb(local_clip)
    None => @math.Rect::empty()
  }
  assert_eq(parent_world_clip, @math.Rect::new(100.0, 50.0, 200.0, 100.0))

  // Child local_ink_bounds includes outer stroke (4px) and drop shadow (offset (4,6), blur 3->9, spread 1)
  // Shadow local bounds: spread(-1,-1,82,42) -> trans(3,5,82,42) -> inflate 9: (-6,-4,100,60) -> [-6,94]x[-4,56]
  // Stroke local bounds: [-4, 84] x [-4, 44]
  // Union: [-6, 94] x [-4, 56]
  let child_local_ink = child.visual.local_ink_bounds(child.rect.size())
  assert_eq(child_local_ink, @math.Rect::from_ltrb(-6.0, -4.0, 94.0, 56.0))
  // Child origin in world: (100+10, 50-20+15) = (110, 45) -> world ink [104, 204] x [41, 101]
  let child_world_ink = w_child_self.transform_rect_aabb(child_local_ink)
  assert_eq(child_world_ink, @math.Rect::from_ltrb(104.0, 41.0, 204.0, 101.0))
  // Clipped to parent container clip [100, 300] x [50, 150] -> [104, 204] x [50, 101]
  child.rendered_world_aabb = child_world_ink.intersection(parent_world_clip)
  assert_eq(
    child.rendered_world_aabb,
    @math.Rect::from_ltrb(104.0, 50.0, 204.0, 101.0),
  )

  // Setting opacity == 0.0 zeroes local_ink_bounds for zero-damage short-circuit
  child.visual = child.visual.with_opacity(0.0)
  assert_true(child.visual.local_ink_bounds(child.rect.size()).is_empty())

  // 3. TextRun single source of truth: ShapedTextId & first_baseline reside on SceneSlot,
  //    supporting deterministic replacement and disposal retirement queue
  let retired : Array[@primitive.ShapedTextId] = []
  let text_slot = MockSceneSlot::new(
    @math.Rect::new(0.0, 0.0, 120.0, 24.0),
    @primitive.NodeVisual::from_text_run(
      @primitive.TextRunVisual::new(
        black,
        decoration=@primitive.TextDecoration::Underline,
      ),
    ),
  )
  let set_shaped_text = fn(
    slot : MockSceneSlot,
    next_id : @primitive.ShapedTextId,
    baseline : Double?,
  ) {
    if slot.shaped_text.is_valid() && slot.shaped_text != next_id {
      retired.push(slot.shaped_text)
    }
    slot.shaped_text = next_id
    slot.first_baseline = baseline
  }
  set_shaped_text(text_slot, @primitive.ShapedTextId::from_raw(101), Some(18.5))
  assert_eq(retired.length(), 0)
  assert_eq(text_slot.first_baseline, Some(18.5))
  assert_eq(
    text_slot.visual.local_ink_bounds(text_slot.rect.size()),
    @math.Rect::new(0.0, 0.0, 120.0, 24.0),
  )
  // Replace with new handle -> old 101 retired
  set_shaped_text(text_slot, @primitive.ShapedTextId::from_raw(202), Some(19.0))
  assert_eq(retired, [@primitive.ShapedTextId::from_raw(101)])
  // Dispose node -> active 202 retired
  if text_slot.shaped_text.is_valid() {
    retired.push(text_slot.shaped_text)
    text_slot.shaped_text = @primitive.ShapedTextId::none()
  }
  assert_eq(retired, [
    @primitive.ShapedTextId::from_raw(101),
    @primitive.ShapedTextId::from_raw(202),
  ])
}

///|
fn hit_test_visual_self(
  visual : @primitive.NodeVisual,
  box_size : @math.Size,
  local_pt : @math.Vec2,
) -> Bool {
  if !visual.pointer_events().tests_self() {
    return false
  }
  match visual.kind() {
    @primitive.VisualKind::Container => false
    @primitive.VisualKind::Box(bv) =>
      bv.contains_local_point(box_size, local_pt)
    @primitive.VisualKind::Path(pv) => pv.contains_local_point(local_pt)
    @primitive.VisualKind::TextRun(_) =>
      @math.Rect::from_origin_size(@math.Vec2::zero(), box_size).contains_point(
        local_pt,
      )
    @primitive.VisualKind::Image(iv) =>
      iv.contains_local_point(box_size, local_pt)
  }
}

///|
test "Downstream Q-05 input consumer: clip gating, PointerEvents routing, rounded & hollow path hit-test" {
  let black = @math.Color::black()
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let blue = @math.Color::from_rgb(0.0, 0.0, 1.0)

  // Parent container with RoundedRect clip (r=20) and BoxNone (passes through self, tests children)
  let parent_size = @math.Size::new(100.0, 100.0)
  let parent_visual = @primitive.NodeVisual::container(
    clip=@primitive.ClipShape::rounded_rect(
      @math.RoundedRect::uniform(
        @math.Rect::from_origin_size(@math.Vec2::zero(), parent_size),
        20.0,
      ),
    ),
    pointer_events=@primitive.PointerEvents::BoxNone,
  )
  assert_false(parent_visual.pointer_events().tests_self())
  assert_true(parent_visual.pointer_events().tests_children())

  // Point (2, 2) in top-left clipped corner: blocked by parent's ClipShape BEFORE entering children
  assert_false(
    parent_visual.clip().contains_local_point(@math.Vec2::new(2.0, 2.0)),
  )
  // Point (50, 50) passes parent clip
  assert_true(
    parent_visual.clip().contains_local_point(@math.Vec2::new(50.0, 50.0)),
  )

  // Overlay with PointerEvents::None skips self & children; BoxOnly tests self & skips children
  let overlay_none = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(red),
    pointer_events=@primitive.PointerEvents::None,
  )
  assert_false(
    hit_test_visual_self(
      overlay_none,
      @math.Size::new(100.0, 100.0),
      @math.Vec2::new(50.0, 50.0),
    ),
  )
  assert_false(overlay_none.pointer_events().tests_children())

  let button_box_only = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(
      blue,
      radii=@math.CornerRadii::uniform(12.0),
      stroke=Some(
        @primitive.StrokeStyle::solid(
          4.0,
          black,
          alignment=@primitive.StrokeAlignment::Outside,
        ),
      ),
    ),
    pointer_events=@primitive.PointerEvents::BoxOnly,
  )
  assert_true(button_box_only.pointer_events().tests_self())
  assert_false(button_box_only.pointer_events().tests_children())
  // Outer stroke point (-2, 50) hits button; clipped outer corner (-3, -3) misses
  assert_true(
    hit_test_visual_self(
      button_box_only,
      @math.Size::new(80.0, 40.0),
      @math.Vec2::new(-2.0, 20.0),
    ),
  )
  assert_false(
    hit_test_visual_self(
      button_box_only,
      @math.Size::new(80.0, 40.0),
      @math.Vec2::new(-3.0, -3.0),
    ),
  )

  // Hollow donut PathVisual layered above a BoxVisual: clicking hole passes through to box below!
  let donut_b = @primitive.VectorPathBuilder::new(
    fill_rule=@primitive.FillRule::EvenOdd,
  )
  donut_b.add_rect(@math.Rect::new(0.0, 0.0, 100.0, 100.0))
  donut_b.add_rect(@math.Rect::new(30.0, 30.0, 40.0, 40.0))
  let donut_visual = @primitive.NodeVisual::from_path(
    @primitive.PathVisual::filled(donut_b.build(), @primitive.Paint::solid(red)),
  )
  let under_box = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::solid(blue),
  )
  let hole_pt = @math.Vec2::new(50.0, 50.0)
  let ring_pt = @math.Vec2::new(15.0, 50.0)
  let hit_layer = fn(pt : @math.Vec2) -> String {
    if hit_test_visual_self(donut_visual, parent_size, pt) {
      "donut"
    } else if hit_test_visual_self(under_box, parent_size, pt) {
      "under_box"
    } else {
      "none"
    }
  }
  assert_eq(hit_layer(hole_pt), "under_box")
  assert_eq(hit_layer(ring_pt), "donut")
}

///|
fn encode_node_ops(
  visual : @primitive.NodeVisual,
  box_size : @math.Size,
  shaped_text : @primitive.ShapedTextId,
  first_baseline : Double?,
  ops : Array[String],
) -> Unit raise {
  if visual.is_transparent() {
    return
  }
  let has_layer = visual.opacity() < 1.0 ||
    visual.blend_mode() != @primitive.BlendMode::Normal
  if has_layer {
    ops.push("PushLayer")
  }
  let has_clip = !visual.clip().is_none()
  match visual.clip() {
    @primitive.ClipShape::None => ()
    @primitive.ClipShape::Rect(_) => ops.push("PushClipRect")
    @primitive.ClipShape::RoundedRect(_) => ops.push("PushClipRoundedRect")
    @primitive.ClipShape::Path(_) => ops.push("PushClipPath")
  }
  match visual.kind() {
    @primitive.VisualKind::Container => ()
    @primitive.VisualKind::Box(bv) => {
      for sh in bv.shadows() {
        if sh.is_visible() && !sh.inset() {
          ops.push("DrawDropShadow")
        }
      }
      if bv.fill().is_visible() {
        match bv.fill() {
          @primitive.Paint::None => ()
          @primitive.Paint::Solid(_) => ops.push("FillBoxSolid")
          @primitive.Paint::LinearGradient(g) => {
            assert_true(g.stop_count() > 0)
            ops.push("FillBoxLinearGradient")
          }
          @primitive.Paint::RadialGradient(g) => {
            assert_true(g.radius() > 0.0)
            ops.push("FillBoxRadialGradient")
          }
        }
      }
      for sh in bv.shadows() {
        if sh.is_visible() && sh.inset() {
          ops.push("DrawInsetShadow")
        }
      }
      match bv.stroke() {
        Some(s) =>
          if s.is_visible() {
            assert_true(s.width().is_finite() && s.miter_limit().is_finite())
            ops.push("StrokeBox")
          }
        None => ()
      }
    }
    @primitive.VisualKind::Path(pv) => {
      let cmds = pv.path().commands()
      assert_true(cmds.length() == pv.path().command_count())
      if pv.fill().is_visible() {
        ops.push("FillPath")
      }
      match pv.stroke() {
        Some(s) => if s.is_visible() { ops.push("StrokePath") }
        None => ()
      }
    }
    @primitive.VisualKind::TextRun(tv) =>
      if tv.is_visible() && shaped_text.is_valid() {
        let _ = first_baseline
        let _ = box_size
        ops.push("DrawShapedText")
        if tv.has_visible_decoration() {
          ops.push("DrawTextDecoration")
        }
      }
    @primitive.VisualKind::Image(iv) =>
      if iv.is_visible() {
        let _ = iv.image().to_raw()
        let _ = iv.source_rect()
        let _ = iv.fit()
        let _ = iv.radii()
        ops.push("DrawImage")
      }
  }
  if has_clip {
    ops.push("PopClip")
  }
  if has_layer {
    ops.push("PopLayer")
  }
}

///|
test "Downstream Q-06 display_list consumer: exhaustive state-stack encoding across all VisualKind variants" {
  let black = @math.Color::black()
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let blue = @math.Color::from_rgb(0.0, 0.0, 1.0)
  let size = @math.Size::new(160.0, 80.0)
  let ops : Array[String] = []

  // 1. Box with linear gradient fill, drop + inset shadows, outer stroke, rounded clip, opacity + blend
  let box_node = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::new(
      fill=@primitive.Paint::linear_gradient(
        @math.Vec2::zero(),
        @math.Vec2::new(160.0, 0.0),
        [
          @primitive.GradientStop::new(0.0, red),
          @primitive.GradientStop::new(1.0, blue),
        ],
      ),
      radii=@math.CornerRadii::uniform(10.0),
      stroke=Some(@primitive.StrokeStyle::solid(2.0, black)),
      shadows=[
        @primitive.BoxShadow::new(@math.Vec2::new(0.0, 4.0), 6.0, 0.0, black),
        @primitive.BoxShadow::new(
          @math.Vec2::new(0.0, 1.0),
          2.0,
          0.0,
          black,
          inset=true,
        ),
      ],
    ),
    opacity=0.9,
    blend_mode=@primitive.BlendMode::Multiply,
    clip=@primitive.ClipShape::rounded_rect(
      @math.RoundedRect::uniform(@math.Rect::new(0.0, 0.0, 160.0, 80.0), 10.0),
    ),
  )
  encode_node_ops(box_node, size, @primitive.ShapedTextId::none(), None, ops)

  // 2. Path with radial gradient fill & miter stroke + path clip
  let circle = @primitive.VectorPath::from_circle(
    @math.Vec2::new(40.0, 40.0),
    30.0,
  )
  let path_node = @primitive.NodeVisual::from_path(
    @primitive.PathVisual::new(
      circle,
      fill=@primitive.Paint::radial_gradient(
        @math.Vec2::new(40.0, 40.0),
        30.0,
        [@primitive.GradientStop::new(0.0, red)],
      ),
      stroke=Some(@primitive.StrokeStyle::solid(3.0, black)),
    ),
    clip=@primitive.ClipShape::path(circle),
  )
  encode_node_ops(path_node, size, @primitive.ShapedTextId::none(), None, ops)

  // 3. TextRun paired with external ShapedTextId + first_baseline
  let text_node = @primitive.NodeVisual::from_text_run(
    @primitive.TextRunVisual::new(
      black,
      decoration=@primitive.TextDecoration::Underline,
      decoration_thickness=1.5,
    ),
  )
  encode_node_ops(
    text_node,
    size,
    @primitive.ShapedTextId::from_raw(55),
    Some(16.0),
    ops,
  )

  // 4. Image with source crop & Cover fit
  let img_node = @primitive.NodeVisual::from_image(
    @primitive.ImageVisual::new(
      @primitive.ImageId::from_raw(12),
      source_rect=Some(@math.Rect::new(0.0, 0.0, 64.0, 64.0)),
      fit=@primitive.ImageFit::Cover,
      radii=@math.CornerRadii::uniform(6.0),
    ),
  )
  encode_node_ops(img_node, size, @primitive.ShapedTextId::none(), None, ops)

  // 5. Container with Rect clip
  let cont_node = @primitive.NodeVisual::container(
    clip=@primitive.ClipShape::rect(@math.Rect::new(0.0, 0.0, 160.0, 80.0)),
  )
  encode_node_ops(cont_node, size, @primitive.ShapedTextId::none(), None, ops)

  // Verify exact expected command sequence and 100% balanced push/pop stack
  assert_eq(ops, [
    "PushLayer", "PushClipRoundedRect", "DrawDropShadow", "FillBoxLinearGradient",
    "DrawInsetShadow", "StrokeBox", "PopClip", "PopLayer", "PushClipPath", "FillPath",
    "StrokePath", "PopClip", "DrawShapedText", "DrawTextDecoration", "DrawImage",
    "PushClipRect", "PopClip",
  ])
  let mut layer_depth = 0
  let mut clip_depth = 0
  for op in ops {
    if op == "PushLayer" {
      layer_depth = layer_depth + 1
    } else if op == "PopLayer" {
      layer_depth = layer_depth - 1
    } else if op == "PushClipRect" ||
      op == "PushClipRoundedRect" ||
      op == "PushClipPath" {
      clip_depth = clip_depth + 1
    } else if op == "PopClip" {
      clip_depth = clip_depth - 1
    }
    assert_true(layer_depth >= 0 && clip_depth >= 0)
  }
  assert_eq(layer_depth, 0)
  assert_eq(clip_depth, 0)
}
