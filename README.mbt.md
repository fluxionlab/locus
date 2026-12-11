# fluxionlab/locus

Retained-mode reactive 2D scene graph core for MoonBit 1.0. Built on `fluxionlab/delta` (`@delta`) as part of the FluxionLab **L2 cross-platform core**, providing Arena-backed scene trees, latched old/new multi-rect damage tracking, geometric hit-testing, and 8-byte-aligned display lists for Desktop (`macOS` + `Windows`), Web (`fluxionlab/facet` Canvas2D/WebGPU), and Mobile (`fluxionlab/basis` GPU views).

- **Project Profile & Milestones**: [`docs/agent-project-profile.md`](docs/agent-project-profile.md)
- **Cross-Repo L2/L3 Seam Contract**: [`docs/l2-architecture-and-seam-contract.md`](docs/l2-architecture-and-seam-contract.md)

## Quick Contract Check

```mbt check
///|
test "readme: ambient scoped scene node and tombstone damage on unmount" {
  let rt = @delta.Runtime::new()
  let scene = @locus.new_scene(rt)
  let tracker = @locus.new_damage_tracker()
  let blue = @locus.Color::from_rgba8(b'\x00', b'\x80', b'\xFF', b'\xFF')
  let scope = rt.create_scope()
  let mut node = @locus.SceneNodeId::none()
  scope.with_scope(() => {
    node = scene.create_node(
      rect=@locus.Rect::new(10.0, 20.0, 80.0, 32.0),
      visual=@locus.NodeVisual::default_box(Solid(blue)),
    )
    assert_eq(
      tracker.sync_and_flush(scene),
      [@locus.Rect::new(10.0, 20.0, 80.0, 32.0)],
    )
  })
  scope.dispose()
  assert_false(scene.is_alive(node))
  // Unmounting emits the last-rendered AABB so the screen clears cleanly
  assert_eq(
    tracker.sync_and_flush(scene),
    [@locus.Rect::new(10.0, 20.0, 80.0, 32.0)],
  )
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
```
