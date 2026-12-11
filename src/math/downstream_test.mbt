///|
/// Downstream black-box consumer verification retiring R-04:
/// Exercises the exact public API patterns required by:
/// - Q-02 (`src/primitive/`): Color, Edges, Size, Rect, CornerRadii, RoundedRect
/// - Q-03 (`src/spatial/`): SceneNodeId Map keys, Rect SAH metrics & DamageTracker area bounds
/// - Q-04 (`src/scene/`): GenArena::alloc_with, user_tag to_u64/from_u64 ABA guard,
///   W_self / W_children dual-matrix kinematics, local_to_world_rect (IME)
/// - Q-05 (`src/input/`) & Q-06 (`src/display_list/`): inverse clip hit-testing,
///   snap_to_pixel_grid, and f64/RGBA8 wire field extraction.

///|
test "Downstream Q-02 primitive consumer pattern: ink outsets, rounded clip, and premultiplied color" {
  // Multi-layer BoxShadow + outer stroke ink outset aggregation via Edges::max and Add
  let stroke_outset = @math.Edges::all(2.0)
  let shadow1 = @math.Edges::new(8.0, 14.0, 18.0, 6.0)
  let shadow2 = @math.Edges::new(12.0, 10.0, 12.0, 12.0)
  let combined_shadow = shadow1.max(shadow2).clamp_non_negative()
  let total_outset = stroke_outset + combined_shadow
  assert_eq(total_outset, @math.Edges::new(14.0, 16.0, 20.0, 14.0))

  // local_ink_bounds(box_size)
  let box_size = @math.Size::new(200.0, 100.0)
  let base_rect = @math.Rect::from_origin_size(@math.Vec2::zero(), box_size)
  let ink_bounds = base_rect.outset(total_outset)
  assert_eq(ink_bounds, @math.Rect::from_ltrb(-14.0, -14.0, 216.0, 120.0))

  // RoundedRect clip and concentric border stroke inset/outset
  let box_rrect = @math.RoundedRect::new(
    base_rect,
    @math.CornerRadii::from_corners(16.0, 16.0, 8.0, 0.0),
  )
  let inner_clip = box_rrect.inset(@math.Edges::all(2.0))
  assert_eq(inner_clip.radii().top_left(), @math.Vec2::new(14.0, 14.0))
  assert_eq(inner_clip.radii().bottom_left(), @math.Vec2::zero())
  // Top-left corner outside arc rejected; center accepted
  assert_false(inner_clip.contains_point(@math.Vec2::new(3.0, 3.0)))
  assert_true(inner_clip.contains_point(@math.Vec2::new(100.0, 50.0)))

  // Color opacity stacking + premultiplied RGBA8 wire output
  let base_color = @math.Color::from_u32_rgba(0x336699FFU)
  let layered = base_color.multiply_opacity(0.5)
  assert_false(layered.is_opaque())
  assert_false(layered.is_transparent())
  let (pr, pg, pb, pa) = layered.to_premultiplied_rgba8()
  assert_eq(pa, 128)
  assert_true(pr <= pa && pg <= pa && pb <= pa)
}

///|
test "Downstream Q-03 spatial & damage consumer pattern: SAH metrics and 4K dual-corner non-bloat" {
  let arena : @math.GenArena[String] = @math.GenArena::new()
  let cursor_id = arena.alloc("cursor")
  let status_id = arena.alloc("status")

  // SceneNodeId as Map key (Eq + Hash) for SpatialIndex handle -> leaf mapping
  let leaves : Map[@math.SceneNodeId, @math.Rect] = Map([])
  let cursor_box = @math.Rect::new(10.0, 10.0, 2.0, 18.0)
  let status_box = @math.Rect::new(3800.0, 2130.0, 16.0, 16.0)
  leaves[cursor_id] = cursor_box
  leaves[status_id] = status_box
  assert_eq(leaves.get(cursor_id), Some(cursor_box))
  assert_eq(leaves.get(status_id), Some(status_box))

  // SAH perimeter & area bloat heuristic rejects merging distant 4K corners
  let merged = cursor_box.union(status_box)
  let combined_area = cursor_box.area() + status_box.area()
  assert_true(combined_area < 1000.0)
  assert_true(merged.area() > combined_area * 1000.0)
  assert_true(
    merged.perimeter() > cursor_box.perimeter() + status_box.perimeter(),
  )
  assert_false(cursor_box.intersects(status_box))

  // Viewport clipping drops off-screen damage cleanly to Rect::empty()
  let viewport = @math.Rect::new(0.0, 0.0, 3840.0, 2160.0)
  let offscreen = @math.Rect::new(4000.0, 100.0, 50.0, 50.0)
  assert_true(offscreen.intersection(viewport).is_empty())
}

///|
#derive(Eq, Debug)
priv struct MockSceneNode {
  id : @math.SceneNodeId
  rect : @math.Rect
  scroll : @math.Vec2
  origin : @math.Vec2
  local_transform : @math.Transform2D
}

///|
test "Downstream Q-04/Q-05/Q-06 scene kinematics, ABA user_tag, rounded scroll hit-test, and wire extraction" {
  let arena : @math.GenArena[MockSceneNode] = @math.GenArena::new()

  // Allocate scrolled container via alloc_with and pack cross-crate user_tag
  let parent_id = arena.alloc_with(fn(id) {
    {
      id,
      rect: @math.Rect::new(100.0, 50.0, 200.0, 120.0),
      scroll: @math.Vec2::new(0.0, 40.0),
      origin: @math.Vec2::zero(),
      local_transform: @math.Transform2D::identity(),
    }
  })
  let child_id = arena.alloc_with(fn(id) {
    {
      id,
      rect: @math.Rect::new(10.0, 50.0, 80.0, 30.0),
      scroll: @math.Vec2::zero(),
      origin: @math.Vec2::new(40.0, 15.0),
      local_transform: @math.Transform2D::scale(1.5, 1.5),
    }
  })

  // user_tag round-trip & ABA rejection on slot reuse
  let parent_tag = parent_id.to_u64()
  assert_eq(@math.SceneNodeId::from_u64(parent_tag), parent_id)
  let temp_id = arena.alloc({
    id: @math.SceneNodeId::none(),
    rect: @math.Rect::empty(),
    scroll: @math.Vec2::zero(),
    origin: @math.Vec2::zero(),
    local_transform: @math.Transform2D::identity(),
  })
  let stale_tag = temp_id.to_u64()
  let _ = arena.remove(temp_id)
  let reused_id = arena.alloc({
    id: @math.SceneNodeId::none(),
    rect: @math.Rect::empty(),
    scroll: @math.Vec2::zero(),
    origin: @math.Vec2::zero(),
    local_transform: @math.Transform2D::identity(),
  })
  assert_eq(reused_id.index(), temp_id.index())
  assert_eq(arena.get(@math.SceneNodeId::from_u64(stale_tag)), None)

  // Q-04 dual-matrix kinematics: W_self vs W_children
  let parent = arena.get(parent_id).unwrap()
  let child = arena.get(child_id).unwrap()
  assert_eq(parent.id, parent_id)
  assert_eq(child.id, child_id)

  let w_parent_self = @math.Transform2D::translate_vec(parent.rect.origin()) *
    @math.Transform2D::around_origin(parent.origin, parent.local_transform)
  let w_parent_children = w_parent_self *
    @math.Transform2D::translate_vec(-parent.scroll)

  // Container's own world rect is unaffected by scroll (still at (100, 50))
  let parent_local_box = @math.Rect::from_origin_size(
    @math.Vec2::zero(),
    parent.rect.size(),
  )
  let parent_world_clip = w_parent_self.transform_rect_aabb(parent_local_box)
  assert_eq(parent_world_clip, @math.Rect::new(100.0, 50.0, 200.0, 120.0))

  // Child shifts upward by -40 from parent scroll and scales 1.5x around its center (40, 15)
  let w_child_self = w_parent_children *
    @math.Transform2D::translate_vec(child.rect.origin()) *
    @math.Transform2D::around_origin(child.origin, child.local_transform)
  let child_local_box = @math.Rect::from_origin_size(
    @math.Vec2::zero(),
    child.rect.size(),
  )
  // Unscaled child top-left in parent_children space: (10, 50) -> world (110, 60)
  // Center is (150, 75), scaled 1.5x -> width 120, height 45 -> [90, 210) x [52.5, 97.5)
  let child_world_aabb = w_child_self.transform_rect_aabb(child_local_box)
  assert_eq(child_world_aabb, @math.Rect::new(90.0, 52.5, 120.0, 45.0))
  // Clipped to parent container clip rect [100, 300) x [50, 170)
  let rendered_child_aabb = child_world_aabb.intersection(parent_world_clip)
  assert_eq(rendered_child_aabb, @math.Rect::new(100.0, 52.5, 110.0, 45.0))

  // Q-05 inverse hit-test with parent RoundedRect clip (r = 20)
  let parent_clip = @math.RoundedRect::uniform(parent_local_box, 20.0)
  // World point (101, 51) -> parent local (1, 1): inside parent_world_clip rect,
  // but OUTSIDE rounded corner of radius 20!
  let corner_world_pt = @math.Vec2::new(101.0, 51.0)
  let parent_local_pt = w_parent_self
    .inverse()
    .unwrap()
    .transform_point(corner_world_pt)
  assert_false(parent_clip.contains_point(parent_local_pt))

  // World point (150, 75) -> passes parent clip AND hits child local center (40, 15)
  let hit_world_pt = @math.Vec2::new(150.0, 75.0)
  let hit_parent_local = w_parent_self
    .inverse()
    .unwrap()
    .transform_point(hit_world_pt)
  assert_true(parent_clip.contains_point(hit_parent_local))
  let hit_child_local = w_child_self
    .inverse()
    .unwrap()
    .transform_point(hit_world_pt)
  assert_true(child_local_box.contains_point(hit_child_local))
  assert_eq(hit_child_local, @math.Vec2::new(40.0, 15.0))

  // Q-06 display_list pixel snapping & 6-Double matrix component extraction
  let snapped = rendered_child_aabb.snap_to_pixel_grid(2.0)
  assert_eq(snapped, @math.Rect::new(100.0, 52.5, 110.0, 45.0))
  let components = [
    w_child_self.a(),
    w_child_self.b(),
    w_child_self.c(),
    w_child_self.d(),
    w_child_self.e(),
    w_child_self.f(),
  ]
  for v in components {
    assert_true(v.is_finite())
  }
}
