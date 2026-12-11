///|
fn approx_v(a : Double, b : Double, eps : Double) -> Bool {
  (a - b).abs() <= eps
}

///|
fn make_star_path_v(fill_rule : @primitive.FillRule) -> @primitive.VectorPath {
  let b = @primitive.VectorPathBuilder::new(fill_rule~)
  let r = 50.0
  let cx = 50.0
  let cy = 50.0
  let pi = 3.141592653589793
  let pts : Array[@math.Vec2] = []
  for i = 0; i < 5; i = i + 1 {
    let angle = -pi * 0.5 + i.to_double() * (2.0 * pi / 5.0)
    pts.push(
      @math.Vec2::new(
        cx + r * @core_math.cos(angle),
        cy + r * @core_math.sin(angle),
      ),
    )
  }
  b.move_to(pts[0])
  b.line_to(pts[2])
  b.line_to(pts[4])
  b.line_to(pts[1])
  b.line_to(pts[3])
  b.close()
  b.build()
}

///|
fn make_donut_path(fill_rule : @primitive.FillRule) -> @primitive.VectorPath {
  let b = @primitive.VectorPathBuilder::new(fill_rule~)
  // Outer CW square [0, 100] x [0, 100]
  b.move_to(@math.Vec2::new(0.0, 0.0))
  b.line_to(@math.Vec2::new(100.0, 0.0))
  b.line_to(@math.Vec2::new(100.0, 100.0))
  b.line_to(@math.Vec2::new(0.0, 100.0))
  b.close()
  // Inner CCW square [30, 70] x [30, 70] (hole under both NonZero and EvenOdd)
  b.move_to(@math.Vec2::new(30.0, 30.0))
  b.line_to(@math.Vec2::new(30.0, 70.0))
  b.line_to(@math.Vec2::new(70.0, 70.0))
  b.line_to(@math.Vec2::new(70.0, 30.0))
  b.close()
  b.build()
}

///|
test "ClipShape 4 variants: contains_local_point, local_aabb, empty clips, Eq/Hash/Debug" {
  // 1. None
  let c_none = @primitive.ClipShape::none()
  assert_true(c_none.is_none())
  assert_eq(c_none.local_aabb(), None)
  assert_true(c_none.contains_local_point(@math.Vec2::new(-1.0e6, 1.0e6)))
  assert_true(c_none.contains_local_point(@math.Vec2::zero()))

  // 2. Rect
  let r = @math.Rect::new(10.0, 20.0, 100.0, 50.0)
  let c_rect = @primitive.ClipShape::rect(r)
  assert_false(c_rect.is_none())
  assert_eq(c_rect.local_aabb(), Some(r))
  assert_true(c_rect.contains_local_point(@math.Vec2::new(10.0, 20.0)))
  assert_true(c_rect.contains_local_point(@math.Vec2::new(50.0, 40.0)))
  assert_false(c_rect.contains_local_point(@math.Vec2::new(110.0, 40.0))) // half-open right edge
  assert_false(c_rect.contains_local_point(@math.Vec2::new(50.0, 70.0))) // half-open bottom edge
  assert_false(c_rect.contains_local_point(@math.Vec2::new(9.9, 20.0)))

  // Empty Rect clip produces Some(Rect::empty()) (clips everything, distinct from None)
  let c_empty_rect = @primitive.ClipShape::rect(@math.Rect::empty())
  assert_false(c_empty_rect.is_none())
  assert_eq(c_empty_rect.local_aabb(), Some(@math.Rect::empty()))
  assert_false(c_empty_rect.contains_local_point(@math.Vec2::zero()))

  // 3. RoundedRect: corner cutoff outside quarter-ellipse must return false
  let rr = @math.RoundedRect::uniform(
    @math.Rect::new(0.0, 0.0, 100.0, 100.0),
    20.0,
  )
  let c_rrect = @primitive.ClipShape::rounded_rect(rr)
  assert_false(c_rrect.is_none())
  assert_eq(c_rrect.local_aabb(), Some(@math.Rect::new(0.0, 0.0, 100.0, 100.0)))
  // Top-left corner (2, 2) is inside bounding rect [0, 100]^2 but outside r=20 arc
  assert_false(c_rrect.contains_local_point(@math.Vec2::new(2.0, 2.0)))
  assert_false(c_rrect.contains_local_point(@math.Vec2::new(98.0, 2.0)))
  assert_false(c_rrect.contains_local_point(@math.Vec2::new(98.0, 98.0)))
  assert_false(c_rrect.contains_local_point(@math.Vec2::new(2.0, 98.0)))
  // Inside rounded arc and center
  assert_true(c_rrect.contains_local_point(@math.Vec2::new(10.0, 10.0)))
  assert_true(c_rrect.contains_local_point(@math.Vec2::new(50.0, 50.0)))

  // 4. Path: NonZero vs EvenOdd self-intersecting star
  let star_nz = make_star_path_v(@primitive.FillRule::NonZero)
  let star_eo = make_star_path_v(@primitive.FillRule::EvenOdd)
  let c_star_nz = @primitive.ClipShape::path(star_nz)
  let c_star_eo = @primitive.ClipShape::path(star_eo)
  assert_false(c_star_nz.is_none())
  assert_eq(c_star_nz.local_aabb(), Some(star_nz.bounds()))
  // Center of pentagram is inside under NonZero, outside under EvenOdd
  assert_true(c_star_nz.contains_local_point(@math.Vec2::new(50.0, 50.0)))
  assert_false(c_star_eo.contains_local_point(@math.Vec2::new(50.0, 50.0)))
  // Tip interior is inside under both
  assert_true(c_star_nz.contains_local_point(@math.Vec2::new(50.0, 10.0)))
  assert_true(c_star_eo.contains_local_point(@math.Vec2::new(50.0, 10.0)))
  // Empty path clip returns Some(Rect::empty()) and rejects points
  let c_empty_path = @primitive.ClipShape::path(@primitive.VectorPath::empty())
  assert_eq(c_empty_path.local_aabb(), Some(@math.Rect::empty()))
  assert_false(c_empty_path.contains_local_point(@math.Vec2::zero()))

  // Eq, Hash, Debug
  let map : Map[@primitive.ClipShape, Int32] = Map([])
  map[c_none] = 1
  map[c_rect] = 2
  map[c_rrect] = 3
  map[c_star_nz] = 4
  map[c_star_eo] = 5
  assert_eq(map.length(), 5)
  assert_eq(map.get(@primitive.ClipShape::None), Some(1))
  assert_eq(map.get(@primitive.ClipShape::Rect(r)), Some(2))
  assert_true(@debug.to_string(c_rrect).length() > 0)
}

///|
test "PointerEvents 4 variants: self/children routing predicates and Eq/Hash/Debug" {
  assert_true(@primitive.PointerEvents::Auto.tests_self())
  assert_true(@primitive.PointerEvents::Auto.tests_children())

  assert_false(@primitive.PointerEvents::None.tests_self())
  assert_false(@primitive.PointerEvents::None.tests_children())

  assert_false(@primitive.PointerEvents::BoxNone.tests_self())
  assert_true(@primitive.PointerEvents::BoxNone.tests_children())

  assert_true(@primitive.PointerEvents::BoxOnly.tests_self())
  assert_false(@primitive.PointerEvents::BoxOnly.tests_children())

  let map : Map[@primitive.PointerEvents, Int32] = Map([])
  map[@primitive.PointerEvents::Auto] = 1
  map[@primitive.PointerEvents::None] = 2
  map[@primitive.PointerEvents::BoxNone] = 3
  map[@primitive.PointerEvents::BoxOnly] = 4
  assert_eq(map.length(), 4)
  assert_true(@debug.to_string(@primitive.PointerEvents::BoxNone).length() > 0)
}

///|
test "TextRunVisual & ImageVisual: sanitization, visibility, rounded hit-test, and updaters" {
  let nan = @double.not_a_number
  let pos_inf = @double.infinity
  let neg_inf = @double.neg_infinity
  let black = @math.Color::black()
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let clear = @math.Color::transparent()

  // TextRunVisual decoration_thickness sanitization (no NaN / Inf / negative / -0.0)
  let t0 = @primitive.TextRunVisual::new(black, decoration_thickness=0.0)
  assert_eq(@primitive.TextRunVisual::new(black, decoration_thickness=nan), t0)
  assert_eq(
    @primitive.TextRunVisual::new(black, decoration_thickness=pos_inf),
    t0,
  )
  assert_eq(
    @primitive.TextRunVisual::new(black, decoration_thickness=neg_inf),
    t0,
  )
  assert_eq(@primitive.TextRunVisual::new(black, decoration_thickness=-3.0), t0)
  assert_eq(@primitive.TextRunVisual::new(black, decoration_thickness=-0.0), t0)
  assert_true(t0.is_visible())
  assert_false(t0.has_visible_decoration())

  // Transparent text with explicit visible decoration color IS visible
  let t_deco_only = @primitive.TextRunVisual::new(
    clear,
    decoration=@primitive.TextDecoration::Underline,
    decoration_color=Some(red),
    decoration_thickness=2.0,
  )
  assert_true(t_deco_only.has_visible_decoration())
  assert_true(t_deco_only.is_visible())
  assert_eq(t_deco_only.decoration(), @primitive.TextDecoration::Underline)
  assert_eq(t_deco_only.decoration_color(), Some(red))
  assert_eq(t_deco_only.decoration_thickness(), 2.0)

  // Transparent text with inherited transparent decoration is NOT visible
  let t_invis_1 = @primitive.TextRunVisual::new(
    clear,
    decoration=@primitive.TextDecoration::LineThrough,
    decoration_thickness=2.0,
  )
  assert_false(t_invis_1.has_visible_decoration())
  assert_false(t_invis_1.is_visible())

  // Transparent text with zero-thickness decoration is NOT visible
  let t_invis_2 = t_deco_only.with_decoration_thickness(0.0)
  assert_false(t_invis_2.has_visible_decoration())
  assert_false(t_invis_2.is_visible())

  // Updaters preserve sanitization
  let t_upd = t0
    .with_color(red)
    .with_decoration(@primitive.TextDecoration::Overline)
    .with_decoration_color(Some(black))
    .with_decoration_thickness(nan)
  assert_eq(t_upd.color(), red)
  assert_eq(t_upd.decoration(), @primitive.TextDecoration::Overline)
  assert_eq(t_upd.decoration_color(), Some(black))
  assert_eq(t_upd.decoration_thickness(), 0.0)

  // All 4 TextDecoration variants distinct
  let deco_map : Map[@primitive.TextDecoration, Int32] = Map([])
  deco_map[@primitive.TextDecoration::None] = 0
  deco_map[@primitive.TextDecoration::Underline] = 1
  deco_map[@primitive.TextDecoration::LineThrough] = 2
  deco_map[@primitive.TextDecoration::Overline] = 3
  assert_eq(deco_map.length(), 4)

  // ImageFit all 5 variants distinct
  let fit_map : Map[@primitive.ImageFit, Int32] = Map([])
  fit_map[@primitive.ImageFit::Fill] = 0
  fit_map[@primitive.ImageFit::Contain] = 1
  fit_map[@primitive.ImageFit::Cover] = 2
  fit_map[@primitive.ImageFit::ScaleDown] = 3
  fit_map[@primitive.ImageFit::None] = 4
  assert_eq(fit_map.length(), 5)

  // ImageVisual validity, rounded hit-testing, and updaters
  let img_none = @primitive.ImageVisual::new(@primitive.ImageId::none())
  assert_false(img_none.is_visible())
  assert_false(
    img_none.contains_local_point(
      @math.Size::new(100.0, 100.0),
      @math.Vec2::new(50.0, 50.0),
    ),
  )

  let crop = @math.Rect::new(10.0, 10.0, 64.0, 64.0)
  let img = @primitive.ImageVisual::new(
    @primitive.ImageId::from_raw(42),
    source_rect=Some(crop),
    fit=@primitive.ImageFit::Cover,
    radii=@math.CornerRadii::uniform(20.0),
  )
  assert_true(img.is_visible())
  assert_eq(img.image(), @primitive.ImageId::from_raw(42))
  assert_eq(img.source_rect(), Some(crop))
  assert_eq(img.fit(), @primitive.ImageFit::Cover)
  assert_eq(img.radii(), @math.CornerRadii::uniform(20.0))
  // Rounded corner cutoff outside arc -> false; interior -> true; empty size -> false
  assert_false(
    img.contains_local_point(
      @math.Size::new(100.0, 100.0),
      @math.Vec2::new(2.0, 2.0),
    ),
  )
  assert_true(
    img.contains_local_point(
      @math.Size::new(100.0, 100.0),
      @math.Vec2::new(50.0, 50.0),
    ),
  )
  assert_false(img.contains_local_point(@math.Size::zero(), @math.Vec2::zero()))

  let img_upd = img
    .with_image(@primitive.ImageId::from_raw(99))
    .with_source_rect(None)
    .with_fit(@primitive.ImageFit::Contain)
    .with_radii(@math.CornerRadii::zero())
  assert_eq(img_upd.image(), @primitive.ImageId::from_raw(99))
  assert_eq(img_upd.source_rect(), None)
  assert_eq(img_upd.fit(), @primitive.ImageFit::Contain)
  assert_true(
    img_upd.contains_local_point(
      @math.Size::new(100.0, 100.0),
      @math.Vec2::new(2.0, 2.0),
    ),
  )
}

///|
test "BoxVisual: defensive shadow array copy, rounded & stroke hit-testing, and ink bounds" {
  let black = @math.Color::black()
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let clear = @math.Color::transparent()

  // Defensive copy of shadows array prevents external alias mutation
  let s1 = @primitive.BoxShadow::new(@math.Vec2::new(6.0, 8.0), 4.0, 2.0, black)
  let s2 = @primitive.BoxShadow::new(
    @math.Vec2::new(-10.0, -5.0),
    2.0,
    0.0,
    black,
  )
  let input_shadows = [s1]
  let bv = @primitive.BoxVisual::solid(
    red,
    radii=@math.CornerRadii::uniform(20.0),
    stroke=Some(
      @primitive.StrokeStyle::solid(
        10.0,
        black,
        alignment=@primitive.StrokeAlignment::Outside,
      ),
    ),
    shadows=input_shadows,
  )
  input_shadows.push(s2)
  input_shadows[0] = @primitive.BoxShadow::new(
    @math.Vec2::zero(),
    0.0,
    0.0,
    clear,
  )
  assert_eq(bv.shadow_count(), 1)
  assert_eq(bv.shadows()[0], s1)

  let out_shadows = bv.shadows()
  out_shadows.clear()
  assert_eq(bv.shadow_count(), 1)

  // Narrow-phase hit-testing: rounded corners + concentric outer stroke expansion
  let size = @math.Size::new(100.0, 100.0)
  // Without stroke: (2, 2) is outside uniform r=20 corner
  let bv_no_stroke = bv.with_stroke(None)
  assert_false(
    bv_no_stroke.contains_local_point(size, @math.Vec2::new(2.0, 2.0)),
  )
  assert_false(
    bv_no_stroke.contains_local_point(size, @math.Vec2::new(-5.0, 50.0)),
  )
  assert_true(
    bv_no_stroke.contains_local_point(size, @math.Vec2::new(50.0, 50.0)),
  )

  // With Outside stroke of width 10: expanded rounded rect is [-10, 110] with r=30
  // Edge point (-8, 50) hits the outer stroke
  assert_true(bv.contains_local_point(size, @math.Vec2::new(-8.0, 50.0)))
  // Point (-11, 50) is outside stroke (even though inside drop shadow!) -> shadows do NOT hit
  assert_false(bv.contains_local_point(size, @math.Vec2::new(-11.0, 50.0)))
  assert_false(bv.contains_local_point(size, @math.Vec2::new(115.0, 50.0)))
  // Point (-9, -9) is inside bounding [-10, 110]^2 but outside expanded r=30 corner arc
  assert_false(bv.contains_local_point(size, @math.Vec2::new(-9.0, -9.0)))
  // Empty box size returns false
  assert_false(bv.contains_local_point(@math.Size::zero(), @math.Vec2::zero()))

  // Center stroke width 10 -> outset 5 -> hits (-4, 50), misses (-6, 50)
  let bv_center = bv.with_stroke(
    Some(
      @primitive.StrokeStyle::solid(
        10.0,
        black,
        alignment=@primitive.StrokeAlignment::Center,
      ),
    ),
  )
  assert_true(bv_center.contains_local_point(size, @math.Vec2::new(-4.0, 50.0)))
  assert_false(
    bv_center.contains_local_point(size, @math.Vec2::new(-6.0, 50.0)),
  )

  // Inside stroke width 10 -> outset 0 -> misses (-1, 50)
  let bv_inside = bv.with_stroke(
    Some(
      @primitive.StrokeStyle::solid(
        10.0,
        black,
        alignment=@primitive.StrokeAlignment::Inside,
      ),
    ),
  )
  assert_false(
    bv_inside.contains_local_point(size, @math.Vec2::new(-1.0, 50.0)),
  )
  // Invisible stroke does NOT expand hit box
  let bv_invis_stroke = bv.with_stroke(
    Some(
      @primitive.StrokeStyle::solid(
        10.0,
        clear,
        alignment=@primitive.StrokeAlignment::Outside,
      ),
    ),
  )
  assert_false(
    bv_invis_stroke.contains_local_point(size, @math.Vec2::new(-1.0, 50.0)),
  )

  // Oversized corner radii clamped by CSS Backgrounds-3 + Outside stroke concentric expansion
  let pill_size = @math.Size::new(40.0, 40.0)
  let bv_pill = @primitive.BoxVisual::solid(
    red,
    radii=@math.CornerRadii::uniform(100.0), // effective (20, 20)
    stroke=Some(
      @primitive.StrokeStyle::solid(
        10.0,
        black,
        alignment=@primitive.StrokeAlignment::Outside,
      ),
    ),
  )
  // Concentric expanded circle has radius 30 around (20, 20)
  assert_false(
    bv_pill.contains_local_point(pill_size, @math.Vec2::new(-8.0, -8.0)),
  )
  assert_true(
    bv_pill.contains_local_point(pill_size, @math.Vec2::new(20.0, -8.0)),
  )

  // Sharp corners + Outside stroke keeps sharp corners (hits (-9, -9))
  let bv_sharp = @primitive.BoxVisual::solid(
    red,
    stroke=Some(
      @primitive.StrokeStyle::solid(
        10.0,
        black,
        alignment=@primitive.StrokeAlignment::Outside,
      ),
    ),
  )
  assert_true(
    bv_sharp.contains_local_point(pill_size, @math.Vec2::new(-9.0, -9.0)),
  )
}

///|
test "NodeVisual visual_outset and local_ink_bounds: multi-shadow, spread collapse, inset, stroke, opacity, and self.clip non-truncation" {
  let black = @math.Color::black()
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)
  let clear = @math.Color::transparent()
  let box_size = @math.Size::new(100.0, 50.0)
  let box_rect = @math.Rect::new(0.0, 0.0, 100.0, 50.0)

  // Multi-layer shadows:
  // sh1: offset (15, 20), blur 5 (extent 15), spread 2 => e=17
  //   outset_edges: top=max(0, 17-20)=0, right=32, bottom=37, left=2
  //   local_bounds: spread(-2,-2,104,54) -> trans(13,18,104,54) -> inflate 15: (-2, 3, 134, 84) -> [-2, 132] x [3, 87]
  let sh1 = @primitive.BoxShadow::new(
    @math.Vec2::new(15.0, 20.0),
    5.0,
    2.0,
    black,
  )
  // sh2: offset (-12, -8), blur 3 (extent 9), spread 1 => e=10
  //   outset_edges: top=18, right=0, bottom=2, left=22
  //   local_bounds: spread(-1,-1,102,52) -> trans(-13,-9,102,52) -> inflate 9: (-22, -18, 120, 70) -> [-22, 98] x [-18, 52]
  let sh2 = @primitive.BoxShadow::new(
    @math.Vec2::new(-12.0, -8.0),
    3.0,
    1.0,
    black,
  )
  // sh3: inset visible shadow (contributes zero outset, but keeps box_rect if alone)
  let sh_inset = @primitive.BoxShadow::new(
    @math.Vec2::new(30.0, 30.0),
    20.0,
    10.0,
    black,
    inset=true,
  )
  // sh4: fully transparent drop shadow (completely ignored)
  let sh_clear = @primitive.BoxShadow::new(
    @math.Vec2::new(99.0, 99.0),
    50.0,
    25.0,
    clear,
  )
  // stroke: Outside width 10 => outset 10 on all sides -> [-10, 110] x [-10, 60]
  let stroke = @primitive.StrokeStyle::solid(
    10.0,
    black,
    alignment=@primitive.StrokeAlignment::Outside,
  )

  let bv = @primitive.BoxVisual::new(
    fill=@primitive.Paint::solid(red),
    stroke=Some(stroke),
    shadows=[sh1, sh2, sh_inset, sh_clear],
  )
  // Attach a tiny self.clip to prove local_ink_bounds does NOT truncate drop shadows / outer stroke!
  let nv = @primitive.NodeVisual::from_box(
    bv,
    clip=@primitive.ClipShape::rect(@math.Rect::new(10.0, 10.0, 5.0, 5.0)),
  )

  // visual_outset = max(Edges::all(10), sh1=(0,32,37,2), sh2=(18,0,2,22)) = (18, 32, 37, 22)
  let expected_outset = @math.Edges::new(18.0, 32.0, 37.0, 22.0)
  assert_eq(nv.visual_outset(), expected_outset)

  // local_ink_bounds = union(box [0,100]x[0,50], stroke [-10,110]x[-10,60], sh1 [-2,132]x[3,87], sh2 [-22,98]x[-18,52])
  // = [-22, 132] x [-18, 87] = Rect::new(-22, -18, 154, 105)
  let ink = nv.local_ink_bounds(box_size)
  assert_eq(ink, @math.Rect::from_ltrb(-22.0, -18.0, 132.0, 87.0))
  assert_true(box_rect.outset(nv.visual_outset()).contains_rect(ink))

  // Even empty self.clip must NOT truncate outer stroke or drop shadows
  let nv_empty_clip = nv.with_clip(
    @primitive.ClipShape::rect(@math.Rect::empty()),
  )
  assert_eq(nv_empty_clip.local_ink_bounds(box_size), ink)

  // opacity == 0.0 zeroes local_ink_bounds, while visual_outset remains non-zero
  let nv_zero_op = nv.with_opacity(0.0)
  assert_true(nv_zero_op.is_transparent())
  assert_eq(nv_zero_op.local_ink_bounds(box_size), @math.Rect::empty())
  assert_eq(nv_zero_op.visual_outset(), expected_outset)

  // Only visible inset shadow (no fill, no stroke) still produces box_rect (zero missed ink!)
  let nv_inset_only = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::new(shadows=[sh_inset]),
  )
  assert_eq(nv_inset_only.visual_outset(), @math.Edges::zero())
  assert_eq(nv_inset_only.local_ink_bounds(box_size), box_rect)

  // Only transparent shadow (no fill, no stroke) produces Rect::empty()
  let nv_clear_only = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::new(shadows=[sh_clear]),
  )
  assert_eq(nv_clear_only.visual_outset(), @math.Edges::zero())
  assert_eq(nv_clear_only.local_ink_bounds(box_size), @math.Rect::empty())

  // Negative spread collapsing shadow to empty (no fill, no stroke) yields Rect::empty()
  let sh_collapsed = @primitive.BoxShadow::new(
    @math.Vec2::new(10.0, 10.0),
    8.0,
    -25.0,
    black,
  )
  let nv_collapsed = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::new(shadows=[sh_collapsed]),
  )
  assert_eq(nv_collapsed.local_ink_bounds(box_size), @math.Rect::empty())

  // Only Inside stroke (no fill, no shadow) produces box_rect
  let nv_inside_only = @primitive.NodeVisual::from_box(
    @primitive.BoxVisual::new(
      stroke=Some(
        @primitive.StrokeStyle::solid(
          4.0,
          black,
          alignment=@primitive.StrokeAlignment::Inside,
        ),
      ),
    ),
  )
  assert_eq(nv_inside_only.visual_outset(), @math.Edges::zero())
  assert_eq(nv_inside_only.local_ink_bounds(box_size), box_rect)

  // Empty box_size always yields Rect::empty() for Box
  assert_eq(nv.local_ink_bounds(@math.Size::zero()), @math.Rect::empty())
}

///|
test "PathVisual & NodeVisual::Path: open fallback, sharp miter apex, overflow negative path, 1D stroked segment, and hollow donut hit" {
  let black = @math.Color::black()
  let red = @math.Color::from_rgb(1.0, 0.0, 0.0)

  // 1. Open path with Inside alignment falls back to Center (D-07 & D-09 consistency)
  let open_b = @primitive.VectorPathBuilder::new()
  open_b.move_to(@math.Vec2::new(0.0, 0.0))
  open_b.line_to(@math.Vec2::new(100.0, 0.0))
  let open_h_line = open_b.build()
  let stroke_inside_sq = @primitive.StrokeStyle::solid(
    10.0,
    black,
    cap=@primitive.StrokeCap::Square,
    join=@primitive.StrokeJoin::Bevel,
    alignment=@primitive.StrokeAlignment::Inside,
  )
  let pv_open = @primitive.PathVisual::stroked(open_h_line, stroke_inside_sq)
  let nv_open = @primitive.NodeVisual::from_path(pv_open)
  // Open path ignores Inside -> Center (half-width 5.0) * Square sqrt(2)
  assert_true(
    approx_v(nv_open.visual_outset().left(), 5.0 * 1.4142135623730951, 1.0e-12),
  )
  // 1D horizontal stroked segment with Square caps: x in [-5, 105], y in [-5, 5] (NON-EMPTY even with box_size=zero!)
  let open_ink = nv_open.local_ink_bounds(@math.Size::zero())
  assert_false(open_ink.is_empty())
  assert_eq(open_ink, @math.Rect::from_ltrb(-5.0, -5.0, 105.0, 5.0))

  // 1D vertical stroked segment with Butt caps: x in [17, 23], y in [-40, 60]
  let vert_b = @primitive.VectorPathBuilder::new()
  vert_b.move_to(@math.Vec2::new(20.0, -40.0))
  vert_b.line_to(@math.Vec2::new(20.0, 60.0))
  let nv_vert = @primitive.NodeVisual::from_path(
    @primitive.PathVisual::stroked(
      vert_b.build(),
      @primitive.StrokeStyle::solid(6.0, black),
    ),
  )
  assert_eq(
    nv_vert.local_ink_bounds(@math.Size::new(10.0, 10.0)),
    @math.Rect::from_ltrb(17.0, -40.0, 23.0, 60.0),
  )

  // 2. Sharp miter spike on closed acute triangle (independent of box_size, overflows into negative coords)
  let tri_b = @primitive.VectorPathBuilder::new()
  tri_b.move_to(@math.Vec2::new(-50.0, 0.0))
  tri_b.line_to(@math.Vec2::new(150.0, 30.0))
  tri_b.line_to(@math.Vec2::new(150.0, -30.0))
  tri_b.close()
  let tri = tri_b.build()
  let miter_stroke = @primitive.StrokeStyle::solid(
    10.0,
    black,
    join=@primitive.StrokeJoin::Miter,
    miter_limit=10.0,
    alignment=@primitive.StrokeAlignment::Outside,
  )
  let nv_tri = @primitive.NodeVisual::from_path(
    @primitive.PathVisual::new(
      tri,
      fill=@primitive.Paint::solid(red),
      stroke=Some(miter_stroke),
    ),
  )
  // Closed path with Outside stroke (w=10) & miter_limit=10 -> visual_outset = 100
  assert_eq(nv_tri.visual_outset(), @math.Edges::all(100.0))
  let tri_ink = nv_tri.local_ink_bounds(@math.Size::new(10.0, 10.0))
  // Apex at (-50, 0) has half-angle atan(30/200) -> 1/sin(theta/2) = sqrt(40900)/30 ~ 6.74125
  // Outside stroke radius r=10 => miter tip extends left of -50 by ~67.4125 to ~ -117.4125
  assert_true(tri_ink.min_x() < -117.0)
  assert_true(tri_ink.max_x() > 159.0)
  assert_true(
    tri.bounds().outset(nv_tri.visual_outset()).contains_rect(tri_ink),
  )

  // Closed path with Inside stroke has zero visual_outset and ink bounds equal to path.bounds()
  let nv_tri_in = @primitive.NodeVisual::from_path(
    @primitive.PathVisual::stroked(
      tri,
      @primitive.StrokeStyle::solid(
        10.0,
        black,
        alignment=@primitive.StrokeAlignment::Inside,
      ),
    ),
  )
  assert_eq(nv_tri_in.visual_outset(), @math.Edges::zero())
  assert_eq(nv_tri_in.local_ink_bounds(@math.Size::zero()), tri.bounds())

  // 3. Hollow donut PathVisual narrow-phase hit-testing
  let donut = make_donut_path(@primitive.FillRule::NonZero)
  let pv_donut = @primitive.PathVisual::new(
    donut,
    fill=@primitive.Paint::solid(red),
    stroke=Some(
      @primitive.StrokeStyle::solid(
        4.0,
        black,
        alignment=@primitive.StrokeAlignment::Outside,
      ),
    ),
  )
  // Center hole passes through! (50, 50) is neither in fill nor on stroke
  assert_false(pv_donut.contains_local_point(@math.Vec2::new(50.0, 50.0)))
  // Ring body hits fill
  assert_true(pv_donut.contains_local_point(@math.Vec2::new(15.0, 50.0)))
  // Outer stroke hits outside [0, 100]
  assert_true(pv_donut.contains_local_point(@math.Vec2::new(-2.0, 50.0)))
  // Outside stroke misses
  assert_false(pv_donut.contains_local_point(@math.Vec2::new(-5.0, 50.0)))

  // Invisible fill + no stroke yields empty ink and never hits
  let pv_empty = @primitive.PathVisual::new(donut, fill=@primitive.Paint::None)
  assert_eq(pv_empty.local_ink_bounds(), @math.Rect::empty())
  assert_false(pv_empty.contains_local_point(@math.Vec2::new(15.0, 50.0)))

  // 4. Miter-limit exceeded degrades to Bevel in stroke_bounds and stays inside visual_outset
  let spike_b = @primitive.VectorPathBuilder::new()
  spike_b.move_to(@math.Vec2::new(0.0, 0.0))
  spike_b.line_to(@math.Vec2::new(200.0, 10.0))
  spike_b.line_to(@math.Vec2::new(200.0, -10.0))
  spike_b.close()
  let spike = spike_b.build()
  // 1/sin(theta/2) = sqrt(40100)/10 ~ 20.025 > miter_limit=4.0 -> degrades to bevel
  let nv_spike = @primitive.NodeVisual::from_path(
    @primitive.PathVisual::stroked(
      spike,
      @primitive.StrokeStyle::solid(
        10.0,
        black,
        join=@primitive.StrokeJoin::Miter,
        miter_limit=4.0,
        alignment=@primitive.StrokeAlignment::Outside,
      ),
    ),
  )
  let spike_ink = nv_spike.local_ink_bounds(
    @math.Size::new(-10.0, @double.not_a_number),
  )
  assert_true(spike_ink.min_x() >= -10.5) // degraded to bevel, NOT blown out to -200
  assert_true(
    spike.bounds().outset(nv_spike.visual_outset()).contains_rect(spike_ink),
  )

  // 5. Curved circle path stroke ink bounds + custom tolerance clip/path hit
  let circle = @primitive.VectorPath::from_circle(
    @math.Vec2::new(50.0, 50.0),
    20.0,
  )
  let nv_circle = @primitive.NodeVisual::from_path(
    @primitive.PathVisual::new(
      circle,
      fill=@primitive.Paint::solid(red),
      stroke=Some(
        @primitive.StrokeStyle::solid(
          6.0,
          black,
          join=@primitive.StrokeJoin::Round,
          alignment=@primitive.StrokeAlignment::Outside,
        ),
      ),
    ),
  )
  let circle_ink = nv_circle.local_ink_bounds(@math.Size::zero())
  assert_true(approx_v(circle_ink.min_x(), 24.0, 1.0e-6))
  assert_true(approx_v(circle_ink.min_y(), 24.0, 1.0e-6))
  assert_true(approx_v(circle_ink.max_x(), 76.0, 1.0e-6))
  assert_true(approx_v(circle_ink.max_y(), 76.0, 1.0e-6))
  let c_circle = @primitive.ClipShape::path(circle)
  assert_true(
    c_circle.contains_local_point(@math.Vec2::new(50.0, 50.0), tolerance=0.05),
  )
  assert_false(
    c_circle.contains_local_point(@math.Vec2::new(31.0, 31.0), tolerance=0.05),
  )
}

///|
test "NodeVisual opacity clamping, Container/TextRun/Image ink bounds, updaters, and Eq/Hash/Debug" {
  let nan = @double.not_a_number
  let pos_inf = @double.infinity
  let neg_inf = @double.neg_infinity
  let black = @math.Color::black()
  let clear = @math.Color::transparent()
  let box_size = @math.Size::new(120.0, 40.0)
  let box_rect = @math.Rect::new(0.0, 0.0, 120.0, 40.0)

  // Opacity clamping & non-finite sanitization
  let c0 = @primitive.NodeVisual::container(opacity=0.0)
  assert_eq(@primitive.NodeVisual::container(opacity=-0.0), c0)
  assert_eq(@primitive.NodeVisual::container(opacity=-0.5), c0)
  assert_eq(@primitive.NodeVisual::container(opacity=nan), c0)
  assert_eq(@primitive.NodeVisual::container(opacity=pos_inf), c0)
  assert_eq(@primitive.NodeVisual::container(opacity=neg_inf), c0)
  assert_eq(@primitive.NodeVisual::container(opacity=2.5).opacity(), 1.0)
  assert_eq(@primitive.NodeVisual::container(opacity=0.4).opacity(), 0.4)

  // Container: always zero outset and empty ink bounds
  let cont = @primitive.NodeVisual::container()
  assert_eq(cont.kind(), @primitive.VisualKind::Container)
  assert_eq(cont.opacity(), 1.0)
  assert_eq(cont.blend_mode(), @primitive.BlendMode::Normal)
  assert_eq(cont.clip(), @primitive.ClipShape::None)
  assert_eq(cont.pointer_events(), @primitive.PointerEvents::Auto)
  assert_eq(cont.visual_outset(), @math.Edges::zero())
  assert_eq(cont.local_ink_bounds(box_size), @math.Rect::empty())

  // TextRun: visible vs transparent vs opacity=0
  let nv_text = @primitive.NodeVisual::from_text_run(
    @primitive.TextRunVisual::new(black),
  )
  assert_eq(nv_text.visual_outset(), @math.Edges::zero())
  assert_eq(nv_text.local_ink_bounds(box_size), box_rect)
  assert_eq(
    nv_text.with_opacity(0.0).local_ink_bounds(box_size),
    @math.Rect::empty(),
  )
  let nv_text_invis = @primitive.NodeVisual::from_text_run(
    @primitive.TextRunVisual::new(clear),
  )
  assert_eq(nv_text_invis.local_ink_bounds(box_size), @math.Rect::empty())
  let nv_text_deco = @primitive.NodeVisual::from_text_run(
    @primitive.TextRunVisual::new(
      clear,
      decoration=@primitive.TextDecoration::Underline,
      decoration_color=Some(black),
      decoration_thickness=1.5,
    ),
  )
  assert_eq(nv_text_deco.local_ink_bounds(box_size), box_rect)

  // Image: valid vs invalid ImageId vs opacity=0
  let nv_img = @primitive.NodeVisual::from_image(
    @primitive.ImageVisual::new(@primitive.ImageId::from_raw(7)),
  )
  assert_eq(nv_img.visual_outset(), @math.Edges::zero())
  assert_eq(nv_img.local_ink_bounds(box_size), box_rect)
  assert_eq(
    nv_img.with_opacity(0.0).local_ink_bounds(box_size),
    @math.Rect::empty(),
  )
  let nv_img_none = @primitive.NodeVisual::from_image(
    @primitive.ImageVisual::new(@primitive.ImageId::none()),
  )
  assert_eq(nv_img_none.local_ink_bounds(box_size), @math.Rect::empty())

  // Updaters & Eq/Hash/Debug
  let updated = cont
    .with_kind(
      @primitive.VisualKind::TextRun(@primitive.TextRunVisual::new(black)),
    )
    .with_opacity(0.75)
    .with_blend_mode(@primitive.BlendMode::Multiply)
    .with_clip(@primitive.ClipShape::rect(box_rect))
    .with_pointer_events(@primitive.PointerEvents::BoxOnly)
  assert_eq(updated.opacity(), 0.75)
  assert_eq(updated.blend_mode(), @primitive.BlendMode::Multiply)
  assert_eq(updated.clip(), @primitive.ClipShape::Rect(box_rect))
  assert_eq(updated.pointer_events(), @primitive.PointerEvents::BoxOnly)

  let nv_map : Map[@primitive.NodeVisual, Int32] = Map([])
  nv_map[cont] = 1
  nv_map[nv_text] = 2
  nv_map[nv_img] = 3
  nv_map[updated] = 4
  assert_eq(nv_map.length(), 4)
  assert_eq(nv_map.get(updated), Some(4))
  assert_true(@debug.to_string(updated).length() > 0)
}
