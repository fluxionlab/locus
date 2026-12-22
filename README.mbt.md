# fluxionlab/locus

Retained-mode reactive 2D vector scene graph core for MoonBit 1.0, built directly on `fluxionlab/delta` (`@delta`) as part of the FluxionLab **L2 cross-platform core**.

Import the unified root facade `fluxionlab/locus` (`@locus`, together with `@delta`) to access all six acyclic subpackages (`math`, `primitive`, `spatial`, `scene`, `input`, `display_list`) and single-frame rendering helpers from a single entry point across `native`, `js`, and `wasm-gc`:

- **Project Profile**: [`docs/agent-project-profile.md`](docs/agent-project-profile.md)
- **Cross-Repo L2/L3 Seam Contract**: [`docs/l2-architecture-and-seam-contract.md`](docs/l2-architecture-and-seam-contract.md)

## 1. Reactive Scene Construction & `@delta` Bindings

Bind visual materials and local transforms directly to `@delta` signals and `Computed` derivations under an `OwnerScope`. Disposing the scope and scene releases every node and reactive subscription with zero Perceus leaks.

An explicit `scope` for a node, value binding, child list or listener must be active in the same runtime. A disposing, disposed, stale or foreign owner is rejected before allocating a resource, evaluating a getter or replacing a binding. Omitting `scope` follows automatic child collection. With no current scope or during `pause_collect_child()`, the caller is responsible for cleanup. An explicit active owner still collects its children during a pause.

During `scene.dispose()`, nested disposal has no effect and cleanup callbacks cannot add nodes, install bindings or write properties. The graph can be reused when disposal returns. If a getter or a previous binding's cleanup disposes the graph, the interrupted binding cannot overwrite the reused root. Cleanup during standalone `remove_node()` can still create nodes.

```mbt check
///|
test "readme: reactive scene graph and @delta bindings" {
  assert_eq(@locus.version(), "0.1.0")
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let scope = rt.create_scope()

  scope.with_scope(() => {
    let active = @delta.atom(rt, false)
    let offset_x = @delta.atom(rt, 12.0)
    let card_visual = @delta.computed(rt, () => {
      let color = if active.get() {
        @locus.Color::from_rgb8(37, 99, 235)
      } else {
        @locus.Color::from_rgb8(100, 116, 139)
      }
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(color, radii=@locus.CornerRadii::uniform(8.0)),
      )
    })

    let card = scene.create_node(
      rect=@locus.Rect::new(0.0, 0.0, 160.0, 48.0),
      scope~,
    )
    assert_true(scene.append_child(scene.root(), card))
    assert_true(scene.bind_visual(card, () => card_visual.get(), scope~))
    assert_true(
      scene.bind_local_transform(
        card,
        () => @locus.Transform2D::translate(offset_x.get(), 20.0),
        scope~,
      ),
    )

    let damage0 = scene.flush_frame()
    assert_false(damage0.is_empty())
    assert_eq(
      scene.local_to_world_point(card, @locus.Vec2::zero()),
      Some(@locus.Vec2::new(12.0, 20.0)),
    )

    @delta.batch(rt, () => {
      active.set(true)
      offset_x.set(40.0)
    })
    let damage1 = scene.flush_frame()
    assert_false(damage1.is_empty())
    assert_eq(
      scene.local_to_world_point(card, @locus.Vec2::zero()),
      Some(@locus.Vec2::new(40.0, 20.0)),
    )
  })

  scope.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
```

## 2. Scroll & Rounded Clip Containers with IME Geometry Queries

`SceneGraph` strictly separates a node's own transform (`W_self`, governing its box and clip frame) from its children's transform (`W_children = W_self * T(-scroll_x, -scroll_y)`), enabling exact desktop IME caret queries via `local_to_world_rect`.

```mbt check
///|
test "readme: scroll clip container and IME local_to_world_rect" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let scope = rt.create_scope()

  let clip_rrect = @locus.RoundedRect::uniform(
    @locus.Rect::new(0.0, 0.0, 240.0, 120.0),
    12.0,
  )
  let scroller = scene.create_node(
    visual=@locus.NodeVisual::container(
      clip=@locus.ClipShape::rounded_rect(clip_rrect),
    ),
    rect=@locus.Rect::new(50.0, 40.0, 240.0, 120.0),
    scroll_offset=@locus.Vec2::new(0.0, 30.0),
    scope~,
  )
  let editor_line = scene.create_node(
    visual=@locus.NodeVisual::from_text_run(
      @locus.TextRunVisual::new(@locus.Color::black()),
    ),
    rect=@locus.Rect::new(16.0, 64.0, 180.0, 20.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), scroller))
  assert_true(scene.append_child(scroller, editor_line))
  let _ = scene.flush_frame()

  // Scroller's own origin stays at (50, 40) while scrolled children shift by (0, -30).
  assert_eq(
    scene.local_to_world_point(scroller, @locus.Vec2::zero()),
    Some(@locus.Vec2::new(50.0, 40.0)),
  )
  let caret_local = @locus.Rect::new(24.0, 2.0, 2.0, 16.0)
  assert_eq(
    scene.local_to_world_rect(editor_line, caret_local),
    Some(@locus.Rect::new(90.0, 76.0, 2.0, 16.0)),
  )

  scope.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
```

### Shaped text lifetime

Nodes can share a non-empty `ShapedTextId`. Detached nodes and the root keep their references. Replacing or clearing text and destroying nodes retire an ID only when its last reference in this graph disappears. Reacquiring it before `scene.drain_retired_shaped_texts()` cancels the notification. Each drain reports IDs once in final release order. Drain after `scene.dispose()` even if no frame follows.

A drain reports that this graph has released its references. L3 must wait for the commit to take effect and for all layout trees, scene graphs, native views and in-flight frames to release the resource before reclaiming it or reusing its ID.

## 3. Damage Tracking, Display Lists & 8-Byte Aligned Binary Wire Protocol

Use `render_frame_with_stats` for zero-serialization JS/Wasm-GC inspection, `render_frame_wire_view` / `WireEncoder::encode_view` for zero-copy `ArrayView[Byte]` Native C-FFI submission, `render_frame_wire` for an immutable `Bytes` snapshot, and `validate_frame_view` / `decode_frame_view` for zero-copy `BytesView` envelope validation and decoding.

**Skip a frame only when `frame.is_noop()` is true** or both wire counts are zero. `has_damage()` and `has_ops()` report the two counts independently. The existing `is_empty()` checks only for zero operations. Removing the last primitive leaves damaged pixels that still need clearing and presentation.

Locus culls unaffected subtrees. Individual draw operations can extend beyond the damage rectangles. The host must clip to their union, clear or restore the background in that region, replay the operations in order under the clip, and present the result. Preserve pixels outside the clip and avoid drawing overlaps twice.

```mbt check
///|
test "readme: display list wire round-trip and static zero-op frame" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let scope = rt.create_scope()
  let viewport = @locus.Rect::new(0.0, 0.0, 1280.0, 720.0)

  let badge = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(
        @locus.Color::from_rgb8(16, 185, 129),
        radii=@locus.CornerRadii::uniform(6.0),
      ),
    ),
    rect=@locus.Rect::new(24.0, 24.0, 96.0, 32.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), badge))

  let (frame, stats) = @locus.render_frame_with_stats(scene, viewport~)
  assert_true(frame.has_damage())
  assert_true(frame.has_ops())
  assert_true(frame.is_stack_balanced())
  assert_true(stats.visited_nodes() > 0)

  // Move the badge and encode via reusable 8-byte aligned WireEncoder.
  assert_true(scene.set_rect(badge, @locus.Rect::new(40.0, 24.0, 96.0, 32.0)))
  let encoder = @locus.wire_encoder(capacity=256)
  let wire_bytes = @locus.render_frame_wire(scene, viewport~, encoder~)
  assert_eq(wire_bytes.length() % @locus.WIRE_ALIGNMENT, 0)
  match @locus.inspect_wire_layout(wire_bytes) {
    Ok((hdr, spans)) => {
      assert_eq(hdr.magic(), @locus.WIRE_MAGIC)
      assert_eq(hdr.version(), @locus.WIRE_VERSION)
      for span in spans {
        assert_true(span.is_aligned())
      }
    }
    Err(_) => fail("expected valid 8-byte aligned wire layout")
  }
  match @locus.decode_frame(wire_bytes) {
    Ok(decoded) => {
      assert_false(decoded.is_noop())
      assert_eq(
        @locus.validate_frame_view(wire_bytes[:]),
        Ok(decoded.op_count()),
      )
      // Zero-copy encode_view matches encode_frame byte-for-byte, and non-zero offset
      // BytesView sub-slices validate and decode without copying.
      let view = encoder.encode_view(decoded)
      assert_eq(view.length(), wire_bytes.length())
      let framed : Array[Byte] = [b'\xAA', b'\xBB', b'\xCC']
      for i = 0; i < view.length(); i = i + 1 {
        framed.push(view[i])
      }
      let envelope = Bytes::from_array(framed)
      let sub = envelope[3:3 + view.length()]
      assert_eq(@locus.validate_frame_view(sub), Ok(decoded.op_count()))
      assert_eq(@locus.decode_frame_view(sub), Ok(decoded))
    }
    Err(_) => fail("expected lossless display frame decode")
  }

  // Subsequent frame without mutations produces 0 ops (header-only zero-copy wire view).
  let static_view = @locus.render_frame_wire_view(scene, viewport~, encoder~)
  assert_eq(static_view.length(), @locus.WIRE_HEADER_BYTES)
  let static_bytes = Bytes::from_array(static_view)
  assert_eq(@locus.validate_frame_view(static_bytes[:]), Ok(0))
  assert_eq(@locus.decode_frame(static_bytes), Ok(@locus.DisplayFrame::empty()))

  scope.dispose()
  let clear = @locus.render_frame(scene, viewport~)
  assert_true(clear.has_damage())
  assert_true(clear.is_empty())
  assert_false(clear.is_noop())
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
```

## 4. Geometric Hit-Testing & `PointerRouter` Event Routing

Combine exact geometric `hit_test` with `PointerRouter` to derive LCA Hover `Enter`/`Leave`, explicit `set_pointer_capture`, and bubbling `stop_propagation` with automatic `OwnerScope` listener teardown.

`scene.diagnostics().is_clean()` checks non-root nodes and bindings. `router.diagnostics().is_clean()` checks listeners and their scopes. For final teardown use `is_strictly_clean()` on both snapshots after disposing the router and scene and draining retired text. This also checks for tracked pointers, captures, live shaped-text IDs and pending retirements.

```mbt check
///|
test "readme: hit_test and PointerRouter hover, capture, and bubbling" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let scope = rt.create_scope()

  let panel = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(241, 245, 249)),
    ),
    rect=@locus.Rect::new(0.0, 0.0, 300.0, 200.0),
    scope~,
  )
  let button = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(
        @locus.Color::from_rgb8(59, 130, 246),
        radii=@locus.CornerRadii::uniform(12.0),
      ),
    ),
    rect=@locus.Rect::new(40.0, 40.0, 120.0, 48.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), panel))
  assert_true(scene.append_child(panel, button))
  let _ = scene.flush_frame()

  // Exact rounded corner check: button center hits button; cut corner misses to panel.
  assert_eq(
    @locus.hit_test(scene, @locus.Vec2::new(100.0, 64.0)).map(fn(r) {
      r.target()
    }),
    Some(button),
  )
  assert_eq(
    @locus.hit_test(scene, @locus.Vec2::new(41.0, 41.0)).map(fn(r) {
      r.target()
    }),
    Some(panel),
  )

  let events : Array[String] = []
  let _ = router.on(
    button,
    @locus.PointerEventKind::Enter,
    fn(_) { events.push("btn:enter") },
    scope~,
  )
  let _ = router.on(
    button,
    @locus.PointerEventKind::Leave,
    fn(_) { events.push("btn:leave") },
    scope~,
  )
  let _ = router.on(
    button,
    @locus.PointerEventKind::Down,
    fn(ctx) {
      events.push("btn:down")
      let _ = router.set_pointer_capture(ctx.event().pointer_id(), button)
      ctx.stop_propagation()
    },
    scope~,
  )
  let _ = router.on(
    panel,
    @locus.PointerEventKind::Down,
    fn(_) { events.push("panel:down") },
    scope~,
  )
  let _ = router.on(
    button,
    @locus.PointerEventKind::Move,
    fn(ctx) { if ctx.event().is_captured() { events.push("btn:drag") } },
    scope~,
  )

  let _ = router.dispatch(
    scene,
    @locus.PointerInput::move_to(@locus.Vec2::new(100.0, 64.0), pointer_id=1),
  )
  let _ = router.dispatch(
    scene,
    @locus.PointerInput::down(@locus.Vec2::new(100.0, 64.0), pointer_id=1),
  )
  // Dragging far outside the button still routes to the captured button.
  let _ = router.dispatch(
    scene,
    @locus.PointerInput::move_to(@locus.Vec2::new(280.0, 180.0), pointer_id=1),
  )
  assert_true(router.release_pointer_capture(1))
  let _ = router.dispatch(
    scene,
    @locus.PointerInput::move_to(@locus.Vec2::new(280.0, 180.0), pointer_id=1),
  )
  assert_eq(events, ["btn:enter", "btn:down", "btn:drag", "btn:leave"])

  scope.dispose()
  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(router.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
```

## 5. Render Planes, Per-Plane Damage & Subtree/Plane Hit-Testing

Partition a single unified `SceneGraph` across multiple render planes (default `@locus.BASE_PLANE = 0`, plus overlay planes such as `1` for sandwich compositing over native views) with physically isolated per-plane damage tracking (`flush_frame_by_plane`), state-stack-balanced per-plane display lists (`build_display_list_for_plane`), and `O(1)/O(K)` subtree/plane hit-testing (`hit_test_subtree*`, `hit_test_plane*`, including inkless transparent dismiss scrims).

```mbt check
///|
test "readme: render planes, per-plane display lists, and subtree/plane hit-testing" {
  let rt = @delta.Runtime::new()
  let scene = @locus.scene_graph(rt)
  let scope = rt.create_scope()
  let viewport = @locus.Rect::new(0.0, 0.0, 800.0, 600.0)
  let overlay_plane = 1

  let base_card = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(@locus.Color::from_rgb8(226, 232, 240)),
    ),
    rect=@locus.Rect::new(20.0, 20.0, 200.0, 120.0),
    scope~,
  )
  let overlay_layer = scene.create_node(
    visual=@locus.NodeVisual::container(),
    rect=viewport,
    plane=Some(overlay_plane),
    scope~,
  )
  let dismiss_scrim = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::new(fill=@locus.Paint::none()),
      pointer_events=@locus.PointerEvents::Auto,
    ),
    rect=@locus.Rect::new(0.0, 0.0, 400.0, 300.0),
    scope~,
  )
  let popover = scene.create_node(
    visual=@locus.NodeVisual::from_box(
      @locus.BoxVisual::solid(
        @locus.Color::from_rgb8(37, 99, 235),
        radii=@locus.CornerRadii::uniform(8.0),
      ),
    ),
    rect=@locus.Rect::new(60.0, 60.0, 120.0, 48.0),
    scope~,
  )
  assert_true(scene.append_child(scene.root(), base_card))
  assert_true(scene.append_child(scene.root(), overlay_layer))
  assert_true(scene.append_child(overlay_layer, dismiss_scrim))
  assert_true(scene.append_child(overlay_layer, popover))

  // Initial flush partitions damage per plane; each plane builds a balanced frame.
  let dmg0 = scene.flush_frame_by_plane(viewport~)
  let base_frame = @locus.build_display_list_for_plane(
    scene,
    @locus.BASE_PLANE,
    dmg0.get(@locus.BASE_PLANE).unwrap_or([]),
  )
  let overlay_frame = @locus.build_display_list_for_plane(
    scene,
    overlay_plane,
    dmg0.get(overlay_plane).unwrap_or([]),
  )
  assert_true(base_frame.has_ops() && base_frame.is_stack_balanced())
  assert_true(overlay_frame.has_ops() && overlay_frame.is_stack_balanced())

  // Updating the base plane leaves the overlay plane completely idle (is_noop).
  assert_true(
    scene.set_rect(base_card, @locus.Rect::new(32.0, 20.0, 200.0, 120.0)),
  )
  let dmg1 = scene.flush_frame_by_plane(viewport~)
  assert_true(dmg1.contains(@locus.BASE_PLANE))
  assert_false(dmg1.contains(overlay_plane))
  assert_true(
    @locus.build_display_list_for_plane(
      scene,
      overlay_plane,
      dmg1.get(overlay_plane).unwrap_or([]),
    ).is_noop(),
  )

  // Plane/subtree hit-testing hits popover and inkless DismissScrim, and passes through blank space.
  assert_eq(
    @locus.hit_test_plane(scene, overlay_plane, @locus.Vec2::new(100.0, 84.0)).map(r => {
        r.target()
      },
    ),
    Some(popover),
  )
  assert_eq(
    @locus.hit_test_subtree(
      scene,
      overlay_layer,
      @locus.Vec2::new(300.0, 200.0),
    ).map(r => r.target()),
    Some(dismiss_scrim),
  )
  assert_eq(
    @locus.hit_test_plane(scene, overlay_plane, @locus.Vec2::new(700.0, 500.0)),
    None,
  )

  scope.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
```

## Development Gates

```bash
# Formatting, .mbti zero-drift, and 3-target (--deny-warn) checks + tests + README doctests
bash scripts/ci.sh

# Full 3-target --release --deny-warn gate across all 7 workspace packages & README.mbt.md
PKGS=()
while IFS= read -r f; do PKGS+=("$(dirname "$f")"); done < <(find ./src -name "moon.pkg" | sort)
moon test --deny-warn --target native --release "${PKGS[@]}" README.mbt.md
moon test --deny-warn --target js --release "${PKGS[@]}" README.mbt.md
moon test --deny-warn --target wasm-gc --release "${PKGS[@]}" README.mbt.md
```
