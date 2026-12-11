# fluxionlab/locus

Retained-mode reactive 2D scene graph core for MoonBit 1.0. Built on `fluxionlab/delta` (`@delta`) as part of the FluxionLab **L2 cross-platform core**, providing Arena-backed scene trees, incremental damage tracking, geometric hit-testing, and flat display lists for Desktop (`macOS` + `Windows`), Web (`fluxionlab/facet` Canvas2D/WebGPU), and Mobile (`fluxionlab/basis` GPU views).

- **Project Profile & Milestones**: [`docs/agent-project-profile.md`](docs/agent-project-profile.md)
- **Cross-Repo L2/L3 Seam Contract**: [`docs/l2-architecture-and-seam-contract.md`](docs/l2-architecture-and-seam-contract.md)

## Quick Contract Check

```mbt check
///|
test "readme: scoped scene node and damage union" {
  let rt = @delta.Runtime::new()
  let scene = @locus.new_scene(rt)
  let tracker = @locus.new_damage_tracker()
  let scope = rt.create_scope()
  let node = scene.create_node(
    rect=@math.Rect::new(0.0, 0.0, 80.0, 32.0),
    scope~,
  )
  tracker.record_node_damage(scene, node)
  assert_eq(tracker.flush_merged(), Some(@math.Rect::new(0.0, 0.0, 80.0, 32.0)))
  scope.dispose()
  assert_false(scene.is_alive(node))
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
```
