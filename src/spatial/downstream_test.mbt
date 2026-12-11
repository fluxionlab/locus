///|
/// Downstream black-box consumer verification (REQ-06 / R-04 downstream part):
/// Exercises zero-modification consumption patterns required by:
/// - Q-04 (`src/scene/`): GenArena + SpatialIndex + DamageTracker frame commit
///   synchronization, ink-outset transitions, static-frame zero work, removal
///   tombstones, ABA generational safety, and viewport resize invalidation.
/// - Q-05 (`src/input/`): SpatialIndex point/rect candidate pruning combined
///   with z-order sorting, ancestor clipping, inverse Transform2D, RoundedRect
///   exact geometry, and pointer-events pass-through.
/// - Q-06 (`src/display_list/`): DamageTracker dirty-rect culled draw emission,
///   static-frame zero draw commands, HiDPI pixel-grid snapping, and 4K dual-corner
///   micro-update isolation.

///|
priv struct MockSceneNode {
  local_box : @math.Rect
  ink_outset : @math.Edges
  mut world_transform : @math.Transform2D
  clip_world : @math.Rect?
  corner_radius : Double
  mut visible : Bool
  interactive : Bool
  z_order : Int32
}

///|
fn MockSceneNode::world_ink_aabb(self : MockSceneNode) -> @math.Rect {
  if !self.visible {
    return @math.Rect::empty()
  }
  let local_ink = self.local_box.outset(self.ink_outset)
  let world = self.world_transform.transform_rect_aabb(local_ink)
  match self.clip_world {
    Some(clip) => world.intersection(clip)
    None => world
  }
}

///|
fn sync_node_frame(
  id : @math.SceneNodeId,
  node : MockSceneNode,
  spatial : @spatial.SpatialIndex,
  damage : @spatial.DamageTracker,
  visual_dirty : Bool,
) -> Unit {
  let old_aabb = spatial.get_aabb(id)
  let new_aabb = node.world_ink_aabb()
  let new_opt : @math.Rect? = if new_aabb.is_empty() {
    None
  } else {
    Some(new_aabb)
  }
  damage.record_transition(old_aabb, new_opt)
  if visual_dirty && !new_aabb.is_empty() {
    damage.record_dirty_rect(new_aabb)
  }
  let _ = spatial.upsert(id, new_aabb)
}

///|
fn unmount_node_frame(
  id : @math.SceneNodeId,
  arena : @math.GenArena[MockSceneNode],
  spatial : @spatial.SpatialIndex,
  damage : @spatial.DamageTracker,
) -> Unit {
  match spatial.get_aabb(id) {
    Some(old_r) => damage.record_removal(old_r)
    None => ()
  }
  let _ = spatial.remove(id)
  let _ = arena.remove(id)
}

///|
test "Downstream Q-04 scene commit: incremental SpatialIndex + DamageTracker lifecycle and ABA safety" {
  let viewport_4k = @math.Rect::new(0.0, 0.0, 3840.0, 2160.0)
  let arena : @math.GenArena[MockSceneNode] = @math.GenArena::new()
  let spatial = @spatial.SpatialIndex::new()
  let damage = @spatial.DamageTracker::new()

  let caret_id = arena.alloc({
    local_box: @math.Rect::new(0.0, 0.0, 2.0, 18.0),
    ink_outset: @math.Edges::zero(),
    world_transform: @math.Transform2D::translate(10.0, 10.0),
    clip_world: None,
    corner_radius: 0.0,
    visible: true,
    interactive: false,
    z_order: 20,
  })
  let badge_id = arena.alloc({
    local_box: @math.Rect::new(0.0, 0.0, 12.0, 12.0),
    ink_outset: @math.Edges::all(2.0),
    world_transform: @math.Transform2D::translate(3802.0, 2132.0),
    clip_world: None,
    corner_radius: 4.0,
    visible: true,
    interactive: true,
    z_order: 15,
  })
  let offscreen_id = arena.alloc({
    local_box: @math.Rect::new(0.0, 0.0, 200.0, 80.0),
    ink_outset: @math.Edges::zero(),
    world_transform: @math.Transform2D::translate(4200.0, 500.0),
    clip_world: None,
    corner_radius: 0.0,
    visible: true,
    interactive: true,
    z_order: 10,
  })

  // Frame 1: Initial mount
  arena.each(fn(id, node) { sync_node_frame(id, node, spatial, damage, false) })
  assert_eq(spatial.active_count(), 3)
  assert_true(spatial.validate_invariants())
  let frame1_dirty = damage.flush(viewport=viewport_4k)
  // Off-screen node dropped; caret (10,10,2,18) & badge (3800,2130,16,16) kept separate
  assert_eq(frame1_dirty, [
    @math.Rect::new(10.0, 10.0, 2.0, 18.0),
    @math.Rect::new(3800.0, 2130.0, 16.0, 16.0),
  ])
  assert_true(damage.is_empty())

  // Frame 2: Static frame -> SpatialIndex O(1) short-circuit, zero damage
  let ids = arena.ids()
  for i = 0; i < ids.length(); i = i + 1 {
    let id = ids[i]
    match arena.get(id) {
      Some(node) => {
        let old = spatial.get_aabb(id)
        let cur = node.world_ink_aabb()
        damage.record_transition(old, Some(cur))
        assert_false(spatial.upsert(id, cur))
        assert_eq(spatial.last_update_visited_nodes(), 0)
      }
      None => fail("node missing")
    }
  }
  assert_eq(damage.flush(viewport=viewport_4k), [])

  // Frame 3: In-place visual blink on caret + 2px move on badge + off-screen move
  match arena.get(badge_id) {
    Some(n) => n.world_transform = @math.Transform2D::translate(3804.0, 2132.0)
    None => fail("badge missing")
  }
  match arena.get(offscreen_id) {
    Some(n) => n.world_transform = @math.Transform2D::translate(4400.0, 600.0)
    None => fail("offscreen missing")
  }
  match arena.get(caret_id) {
    Some(n) => sync_node_frame(caret_id, n, spatial, damage, true)
    None => fail("caret missing")
  }
  match arena.get(badge_id) {
    Some(n) => sync_node_frame(badge_id, n, spatial, damage, false)
    None => fail("badge missing")
  }
  match arena.get(offscreen_id) {
    Some(n) => sync_node_frame(offscreen_id, n, spatial, damage, false)
    None => fail("offscreen missing")
  }
  let frame3_dirty = damage.flush(viewport=viewport_4k)
  // Caret stays (10,10,2,18); badge old (3800,2130,16,16) & new (3802,2130,16,16) coalesce to (3800,2130,18,16)
  assert_eq(frame3_dirty, [
    @math.Rect::new(10.0, 10.0, 2.0, 18.0),
    @math.Rect::new(3800.0, 2130.0, 18.0, 16.0),
  ])
  assert_true(frame3_dirty[0].area() + frame3_dirty[1].area() < 1000.0)

  // Frame 4: Hide caret + unmount badge + reuse badge slot (ABA guard)
  match arena.get(caret_id) {
    Some(n) => {
      n.visible = false
      sync_node_frame(caret_id, n, spatial, damage, false)
    }
    None => fail("caret missing")
  }
  unmount_node_frame(badge_id, arena, spatial, damage)
  assert_false(spatial.contains(caret_id))
  assert_false(spatial.contains(badge_id))
  assert_eq(spatial.active_count(), 1)

  // Allocate new node reusing badge's freed slot with higher generation
  let replacement_id = arena.alloc({
    local_box: @math.Rect::new(0.0, 0.0, 50.0, 50.0),
    ink_outset: @math.Edges::zero(),
    world_transform: @math.Transform2D::translate(500.0, 500.0),
    clip_world: None,
    corner_radius: 0.0,
    visible: true,
    interactive: true,
    z_order: 5,
  })
  assert_eq(replacement_id.index(), badge_id.index())
  assert_true(replacement_id.gen() != badge_id.gen())
  match arena.get(replacement_id) {
    Some(n) => sync_node_frame(replacement_id, n, spatial, damage, false)
    None => fail("replacement missing")
  }
  // Stale handle removal must NOT remove the replacement occupant
  assert_false(spatial.remove(badge_id))
  assert_true(spatial.contains(replacement_id))
  assert_true(spatial.validate_invariants())

  let frame4_dirty = damage.flush(viewport=viewport_4k)
  // Covers hidden caret tombstone, unmounted badge tombstone, and newly mounted replacement
  assert_eq(frame4_dirty, [
    @math.Rect::new(10.0, 10.0, 2.0, 18.0),
    @math.Rect::new(500.0, 500.0, 50.0, 50.0),
    @math.Rect::new(3802.0, 2130.0, 16.0, 16.0),
  ])

  // Frame 5: Viewport resize invalidation
  let resized_vp = @math.Rect::new(0.0, 0.0, 2560.0, 1440.0)
  damage.mark_full_viewport()
  assert_false(damage.is_empty())
  assert_eq(damage.flush(viewport=resized_vp), [resized_vp])
  assert_eq(damage.flush(viewport=resized_vp), [])
}

///|
fn hit_test_point(
  world_pt : @math.Vec2,
  arena : @math.GenArena[MockSceneNode],
  spatial : @spatial.SpatialIndex,
) -> @math.SceneNodeId? {
  let candidates : Array[(@math.SceneNodeId, Int32)] = []
  spatial.query_point_each(world_pt, fn(id) {
    match arena.get(id) {
      Some(node) =>
        if node.visible && node.interactive {
          candidates.push((id, node.z_order))
        }
      None => ()
    }
  })
  // Sort by z_order descending (topmost first)
  candidates.sort_by(fn(a, b) { b.1 - a.1 })
  for i = 0; i < candidates.length(); i = i + 1 {
    let id = candidates[i].0
    match arena.get(id) {
      Some(node) => {
        match node.clip_world {
          Some(clip) => if !clip.contains_point(world_pt) { continue }
          None => ()
        }
        match node.world_transform.inverse() {
          Some(inv) => {
            let local_pt = inv.transform_point(world_pt)
            let shape = if node.corner_radius > 0.0 {
              @math.RoundedRect::uniform(node.local_box, node.corner_radius)
            } else {
              @math.RoundedRect::from_rect(node.local_box)
            }
            if shape.contains_point(local_pt) {
              return Some(id)
            }
          }
          None => ()
        }
      }
      None => ()
    }
  }
  None
}

///|
test "Downstream Q-05 input hit-testing: spatial pruning, rounded corners, scroll clip, and pass-through" {
  let arena : @math.GenArena[MockSceneNode] = @math.GenArena::new()
  let spatial = @spatial.SpatialIndex::new()

  // Background panel (z=0)
  let bg_id = arena.alloc({
    local_box: @math.Rect::new(0.0, 0.0, 600.0, 400.0),
    ink_outset: @math.Edges::zero(),
    world_transform: @math.Transform2D::identity(),
    clip_world: None,
    corner_radius: 0.0,
    visible: true,
    interactive: true,
    z_order: 0,
  })
  // Rounded card (z=10) at (100, 100, 200, 120) with 24px corner radius
  let card_id = arena.alloc({
    local_box: @math.Rect::new(0.0, 0.0, 200.0, 120.0),
    ink_outset: @math.Edges::zero(),
    world_transform: @math.Transform2D::translate(100.0, 100.0),
    clip_world: None,
    corner_radius: 24.0,
    visible: true,
    interactive: true,
    z_order: 10,
  })
  // Non-interactive overlay badge (z=30) covering card center -> must pass through!
  let overlay_id = arena.alloc({
    local_box: @math.Rect::new(0.0, 0.0, 60.0, 60.0),
    ink_outset: @math.Edges::zero(),
    world_transform: @math.Transform2D::translate(170.0, 130.0),
    clip_world: None,
    corner_radius: 0.0,
    visible: true,
    interactive: false,
    z_order: 30,
  })
  // Scrolled child button (z=20) clipped to [100..300] x [100..180], positioned at (120, 150, 80, 60)
  let btn_id = arena.alloc({
    local_box: @math.Rect::new(0.0, 0.0, 80.0, 60.0),
    ink_outset: @math.Edges::zero(),
    world_transform: @math.Transform2D::translate(120.0, 150.0),
    clip_world: Some(@math.Rect::new(100.0, 100.0, 200.0, 80.0)),
    corner_radius: 0.0,
    visible: true,
    interactive: true,
    z_order: 20,
  })

  arena.each(fn(id, node) { let _ = spatial.upsert(id, node.world_ink_aabb()) })
  assert_eq(spatial.active_count(), 4)
  assert_true(spatial.contains(overlay_id))

  // Inside button (above clip bottom y=180) hits button
  assert_eq(
    hit_test_point(@math.Vec2::new(150.0, 165.0), arena, spatial),
    Some(btn_id),
  )

  // Below scroll clip (y=195) misses clipped button and hits card
  assert_eq(
    hit_test_point(@math.Vec2::new(150.0, 195.0), arena, spatial),
    Some(card_id),
  )

  // Under non-interactive overlay (210, 145) passes through to card
  assert_eq(
    hit_test_point(@math.Vec2::new(210.0, 145.0), arena, spatial),
    Some(card_id),
  )

  // Outside rounded corner arc at (102, 102) misses card and falls back to background panel
  assert_eq(
    hit_test_point(@math.Vec2::new(102.0, 102.0), arena, spatial),
    Some(bg_id),
  )

  // Outside entire scene returns None
  assert_eq(hit_test_point(@math.Vec2::new(900.0, 900.0), arena, spatial), None)

  // Removing button immediately routes previous hit point to card underneath
  let _ = spatial.remove(btn_id)
  let _ = arena.remove(btn_id)
  assert_eq(
    hit_test_point(@math.Vec2::new(150.0, 165.0), arena, spatial),
    Some(card_id),
  )

  // Marquee selection via query_rect
  let marquee = @math.Rect::new(160.0, 120.0, 80.0, 80.0)
  let selected = spatial.query_rect(marquee)
  assert_eq(selected.length(), 3)
  assert_true(selected.contains(bg_id))
  assert_true(selected.contains(card_id))
  assert_true(selected.contains(overlay_id))
}

///|
test "Downstream Q-06 display list: static-frame zero draw and 4K dirty-rect culled rendering" {
  let viewport_4k = @math.Rect::new(0.0, 0.0, 3840.0, 2160.0)
  let spatial = @spatial.SpatialIndex::new()
  let damage = @spatial.DamageTracker::new()
  let arena : @math.GenArena[@math.Rect] = @math.GenArena::new()

  // Populate 16x16 = 256 grid widgets inside middle canvas [200..3400] x [200..1800]
  let widget_ids : Array[@math.SceneNodeId] = []
  for gy = 0; gy < 16; gy = gy + 1 {
    for gx = 0; gx < 16; gx = gx + 1 {
      let r = @math.Rect::new(
        (200 + gx * 200).to_double(),
        (200 + gy * 100).to_double(),
        120.0,
        60.0,
      )
      let id = arena.alloc(r)
      widget_ids.push(id)
      let _ = spatial.upsert(id, r)
    }
  }
  let caret_rect = @math.Rect::new(10.0, 10.0, 2.0, 18.0)
  let caret_id = arena.alloc(caret_rect)
  let _ = spatial.upsert(caret_id, caret_rect)

  let status_rect = @math.Rect::new(3800.0, 2130.0, 16.0, 16.0)
  let status_id = arena.alloc(status_rect)
  let _ = spatial.upsert(status_id, status_rect)
  assert_eq(spatial.active_count(), 258)

  // Helper simulating DisplayList dirty-rect culled emission
  let emit_frame = fn() -> (Int32, Array[@math.SceneNodeId], Double) {
    let dirty_rects = damage.flush(viewport=viewport_4k)
    if dirty_rects.is_empty() {
      return (0, [], 0.0)
    }
    let touched : Array[@math.SceneNodeId] = []
    let seen : Map[@math.SceneNodeId, Bool] = Map([])
    let mut area = 0.0
    for i = 0; i < dirty_rects.length(); i = i + 1 {
      let snapped = dirty_rects[i].snap_to_pixel_grid(2.0)
      area = area + snapped.area()
      spatial.query_rect_each(snapped, fn(id) {
        if !seen.contains(id) {
          seen[id] = true
          touched.push(id)
        }
      })
    }
    (dirty_rects.length(), touched, area)
  }

  // Frame A: Static frame -> zero dirty rects, zero draw commands
  let (pass_a, drawn_a, area_a) = emit_frame()
  assert_eq(pass_a, 0)
  assert_eq(drawn_a, [])
  assert_eq(area_a, 0.0)

  // Frame B: Concurrent 4K dual-corner micro-updates -> only 2 of 258 nodes drawn!
  damage.record_dirty_rect(caret_rect)
  damage.record_dirty_rect(status_rect)
  let (pass_b, drawn_b, area_b) = emit_frame()
  assert_eq(pass_b, 2)
  assert_true(area_b < 1000.0)
  assert_eq(drawn_b.length(), 2)
  assert_true(drawn_b.contains(caret_id))
  assert_true(drawn_b.contains(status_id))

  // Frame C: Remove one grid widget -> tombstone rect covers its exact old slot,
  // removed widget is absent from spatial query results
  let doomed_id = widget_ids[42]
  match spatial.get_aabb(doomed_id) {
    Some(old_r) => {
      damage.record_removal(old_r)
      assert_true(spatial.remove(doomed_id))
      let _ = arena.remove(doomed_id)
    }
    None => fail("widget 42 missing")
  }
  let (pass_c, drawn_c, area_c) = emit_frame()
  assert_eq(pass_c, 1)
  assert_eq(area_c, 120.0 * 60.0)
  assert_false(drawn_c.contains(doomed_id))
  assert_eq(drawn_c, [])
  assert_true(spatial.validate_invariants())
}
