///|
fn text_visual(r : Int32, g : Int32, b : Int32) -> @primitive.NodeVisual {
  @primitive.NodeVisual::from_text_run(
    @primitive.TextRunVisual::new(@math.Color::from_rgb8(r, g, b)),
  )
}

///|
test "layout seam: single/batch writes, baseline NaN normalization, and in-place text visual damage" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let txt = scene.create_node(visual=text_visual(20, 20, 20))
  assert_true(scene.append_child(root, txt))

  let st1 = @primitive.ShapedTextId::from_raw(10)
  let st2 = @primitive.ShapedTextId::from_raw(20)
  let r1 = @math.Rect::new(12.0, 24.0, 180.0, 32.0)
  let cs1 = @math.Size::new(240.0, 32.0)

  assert_true(
    scene.apply_layout(
      txt,
      r1,
      content_size=cs1,
      first_baseline=Some(24.5),
      shaped_text=st1,
    ),
  )
  assert_eq(scene.rect(txt), Some(r1))
  assert_eq(scene.content_size(txt), Some(cs1))
  assert_eq(scene.first_baseline(txt), Some(24.5))
  assert_eq(scene.shaped_text(txt), Some(st1))
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_eq(scene.flush_frame(), [r1])

  // Omitting optional parameters preserves existing content_size, first_baseline, and shaped_text.
  assert_true(scene.apply_layout(txt, r1))
  assert_eq(scene.content_size(txt), Some(cs1))
  assert_eq(scene.first_baseline(txt), Some(24.5))
  assert_eq(scene.shaped_text(txt), Some(st1))
  assert_eq(scene.flush_frame(), [])

  // Same-value shaped_text write short-circuits with 0 retirement and 0 damage.
  assert_true(scene.set_shaped_text(txt, st1))
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_eq(scene.flush_frame(), [])

  // In-place shaped_text replacement retires st1 and triggers visual damage with 0 transform recomputes.
  assert_true(scene.set_shaped_text(txt, st2))
  assert_eq(scene.shaped_text(txt), Some(st2))
  assert_eq(scene.retired_shaped_text_count(), 1)
  assert_eq(scene.drain_retired_shaped_texts(), [st1])
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_eq(scene.flush_frame(), [r1])
  assert_eq(scene.last_flush_recomputed_nodes(), 0)

  // Non-finite baseline inputs (NaN / +Inf / -Inf) normalize to None; LayoutUpdate Eq stays NaN-free.
  let nan = 0.0 / 0.0
  let pos_inf = 1.0 / 0.0
  let neg_inf = -1.0 / 0.0
  assert_true(scene.set_first_baseline(txt, Some(nan)))
  assert_eq(scene.first_baseline(txt), None)
  assert_eq(scene.flush_frame(), [r1])

  let u_nan = @scene.LayoutUpdate::for_node(txt, r1, first_baseline=Some(nan))
  let u_inf = @scene.LayoutUpdate::for_user_tag(
    txt.to_u64(),
    r1,
    first_baseline=Some(pos_inf),
  )
  let u_neg_inf = @scene.LayoutUpdate::for_user_tag(
    txt.to_u64(),
    r1,
    first_baseline=Some(neg_inf),
  )
  assert_eq(u_nan, u_inf)
  assert_eq(u_inf, u_neg_inf)
  assert_eq(u_nan.user_tag(), txt.to_u64())
  assert_eq(u_nan.rect(), r1)
  assert_eq(u_nan.content_size(), None)
  assert_eq(u_nan.first_baseline(), Some(None))
  assert_eq(u_nan.shaped_text(), None)

  // Explicit baseline clear via apply_layout_by_user_tag.
  assert_true(scene.set_first_baseline(txt, Some(18.0)))
  assert_eq(scene.first_baseline(txt), Some(18.0))
  assert_true(
    scene.apply_layout_by_user_tag(txt.to_u64(), r1, first_baseline=None),
  )
  assert_eq(scene.first_baseline(txt), None)

  // Invalid / none handles return false with zero side effects.
  assert_false(scene.set_content_size(@math.SceneNodeId::none(), cs1))
  assert_false(scene.set_first_baseline(@math.SceneNodeId::none(), Some(10.0)))
  assert_false(scene.set_shaped_text(@math.SceneNodeId::none(), st1))
  assert_false(scene.apply_layout(@math.SceneNodeId::none(), r1))
  assert_false(scene.apply_layout_by_user_tag(0UL, r1))

  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [st2])
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "layout seam: same-frame slot reuse ABA user_tag write is 100% rejected without pollution" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let n1 = scene.create_node(visual=text_visual(10, 10, 10))
  assert_true(scene.append_child(root, n1))
  let stale_tag = n1.to_u64()
  let st1 = @primitive.ShapedTextId::from_raw(1)
  assert_true(scene.set_shaped_text(n1, st1))

  // Remove n1 and immediately allocate n2 in the same frame -> slot index is reused with a newer generation!
  assert_true(scene.remove_node(n1))
  assert_eq(scene.drain_retired_shaped_texts(), [st1])

  let n2 = scene.create_node(visual=text_visual(30, 40, 50))
  assert_true(scene.append_child(root, n2))
  assert_eq(n2.index(), n1.index())
  assert_not_eq(n2.gen(), n1.gen())

  let r2 = @math.Rect::new(50.0, 60.0, 120.0, 28.0)
  let cs2 = @math.Size::new(120.0, 28.0)
  let st2 = @primitive.ShapedTextId::from_raw(2)
  assert_true(
    scene.apply_layout(
      n2,
      r2,
      content_size=cs2,
      first_baseline=Some(21.0),
      shaped_text=st2,
    ),
  )
  ignore(scene.flush_frame())

  // Stale ABA tag targeting the reused slot MUST fail and leave n2 + retirement queue 100% untouched.
  let st_poison = @primitive.ShapedTextId::from_raw(999)
  assert_false(
    scene.apply_layout_by_user_tag(
      stale_tag,
      @math.Rect::new(999.0, 999.0, 1.0, 1.0),
      content_size=@math.Size::new(1.0, 1.0),
      first_baseline=Some(99.0),
      shaped_text=st_poison,
    ),
  )
  assert_eq(scene.rect(n2), Some(r2))
  assert_eq(scene.content_size(n2), Some(cs2))
  assert_eq(scene.first_baseline(n2), Some(21.0))
  assert_eq(scene.shaped_text(n2), Some(st2))
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_eq(scene.flush_frame(), [])

  // Batch containing stale ABA tag, zero tag, out-of-bounds tag, negative-index forged tag, and valid live node.
  let oob_tag : UInt64 = (1UL << 32) | 999999UL
  let neg_idx_tag : UInt64 = (1UL << 32) | 0xFFFFFFFFUL
  let r2_next = @math.Rect::new(55.0, 65.0, 130.0, 30.0)
  let st3 = @primitive.ShapedTextId::from_raw(3)
  let applied = scene.apply_layout_batch([
    @scene.LayoutUpdate::for_user_tag(
      stale_tag,
      @math.Rect::new(0.0, 0.0, 1.0, 1.0),
      shaped_text=st_poison,
    ),
    @scene.LayoutUpdate::for_user_tag(
      0UL,
      @math.Rect::new(0.0, 0.0, 1.0, 1.0),
      shaped_text=st_poison,
    ),
    @scene.LayoutUpdate::for_user_tag(
      oob_tag,
      @math.Rect::new(0.0, 0.0, 1.0, 1.0),
      shaped_text=st_poison,
    ),
    @scene.LayoutUpdate::for_user_tag(
      neg_idx_tag,
      @math.Rect::new(0.0, 0.0, 1.0, 1.0),
      shaped_text=st_poison,
    ),
    @scene.LayoutUpdate::for_node(n2, r2_next, shaped_text=st3),
  ])
  assert_eq(applied, 1)
  assert_eq(scene.rect(n2), Some(r2_next))
  assert_eq(scene.shaped_text(n2), Some(st3))
  assert_eq(scene.drain_retired_shaped_texts(), [st2])

  // Root shaped text retirement + double dispose() idempotency.
  let st_root = @primitive.ShapedTextId::from_raw(4)
  assert_true(scene.set_shaped_text(root, st_root))
  scene.dispose()
  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [st3, st_root])
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "ShapedTextId deterministic FIFO retirement across replacement, subtree remove_node, OwnerScope::dispose, and SceneGraph::dispose" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let root = scene.root()

  let s1 = @primitive.ShapedTextId::from_raw(11)
  let s2 = @primitive.ShapedTextId::from_raw(22)
  let s3 = @primitive.ShapedTextId::from_raw(33)
  let s4 = @primitive.ShapedTextId::from_raw(44)
  let s5 = @primitive.ShapedTextId::from_raw(55)
  let s6 = @primitive.ShapedTextId::from_raw(66)
  let s7 = @primitive.ShapedTextId::from_raw(77)

  // 1. Replacement chain including clearing to ShapedTextId::none().
  let n_rep = scene.create_node()
  assert_true(scene.set_shaped_text(n_rep, @primitive.ShapedTextId::none()))
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_true(scene.set_shaped_text(n_rep, s1))
  assert_true(scene.set_shaped_text(n_rep, s1)) // same value -> no retirement
  assert_true(scene.set_shaped_text(n_rep, s2)) // retires s1
  assert_true(scene.set_shaped_text(n_rep, @primitive.ShapedTextId::none())) // retires s2
  assert_eq(scene.drain_retired_shaped_texts(), [s1, s2])
  assert_eq(scene.drain_retired_shaped_texts(), [])
  assert_true(scene.remove_node(n_rep)) // holds none -> 0 retired
  assert_eq(scene.retired_shaped_text_count(), 0)

  // 2. Recursive subtree remove_node retires in deterministic pre-order FIFO.
  let p = scene.create_node()
  let c1 = scene.create_node()
  let c1_leaf = scene.create_node()
  let c2 = scene.create_node()
  assert_true(scene.append_child(root, p))
  assert_true(scene.append_child(p, c1))
  assert_true(scene.append_child(c1, c1_leaf))
  assert_true(scene.append_child(p, c2))

  assert_true(scene.set_shaped_text(p, s3))
  // c1 has none -> skipped
  assert_true(scene.set_shaped_text(c1_leaf, s4))
  assert_true(scene.set_shaped_text(c2, s5))

  // Detaching c2 does NOT retire s5.
  assert_true(scene.remove_child(p, c2))
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_true(scene.append_child(p, c2))

  assert_true(scene.remove_node(p))
  assert_eq(scene.drain_retired_shaped_texts(), [s3, s4, s5])

  // 3. OwnerScope::dispose() deterministically retires handles on scope-owned nodes.
  let scope = rt.create_scope()
  let ns = scene.create_node(scope~)
  assert_true(scene.set_shaped_text(ns, s6))
  scope.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [s6])

  // 4. SceneGraph::dispose() preserves retirement queue for post-dispose host drain.
  let n_final = scene.create_node()
  assert_true(scene.set_shaped_text(n_final, s7))
  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [s7])
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_true(scene.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "shared shaped text: last node retires once across separate or same-frame removals" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let shared = @primitive.ShapedTextId::from_raw(42)
  let rect = @math.Rect::new(0.0, 0.0, 24.0, 12.0)
  for split_frame in [true, false] {
    let a = scene.create_node(visual=text_visual(0, 0, 0))
    let b = scene.create_node(visual=text_visual(0, 0, 0))
    assert_true(scene.append_child(scene.root(), a))
    assert_true(scene.append_child(scene.root(), b))
    assert_eq(
      scene.apply_layout_batch([
        @scene.LayoutUpdate::for_node(a, rect, shaped_text=shared),
        @scene.LayoutUpdate::for_node(b, rect, shaped_text=shared),
      ]),
      2,
    )
    assert_eq(scene.diagnostics().active_shaped_texts, 1)
    ignore(scene.flush_frame())
    assert_true(scene.remove_node(a))
    if split_frame {
      ignore(scene.flush_frame())
      assert_eq(scene.retired_shaped_text_count(), 0)
      assert_eq(scene.drain_retired_shaped_texts(), [])
      assert_eq(scene.shaped_text(b), Some(shared))
    }
    assert_true(scene.remove_node(b))
    ignore(scene.flush_frame())
    assert_eq(scene.retired_shaped_text_count(), 1)
    assert_eq(scene.drain_retired_shaped_texts(), [shared])
    assert_eq(scene.drain_retired_shaped_texts(), [])
  }
  scene.dispose()
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "shaped text: handoff cancels retirement, detach keeps ownership and dispose releases root last" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let id = @primitive.ShapedTextId::from_raw(42)
  let first = scene.create_node()
  let second = scene.create_node()
  assert_true(scene.append_child(scene.root(), second))
  assert_true(scene.set_shaped_text(first, id))
  assert_true(scene.remove_node(first))
  assert_eq(scene.retired_shaped_text_count(), 1)
  assert_true(scene.set_shaped_text(second, id))
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_true(scene.remove_child(scene.root(), second))
  ignore(scene.flush_frame())
  assert_eq(scene.drain_retired_shaped_texts(), [])
  assert_true(scene.set_shaped_text(scene.root(), id))
  assert_true(scene.set_shaped_text(second, @primitive.ShapedTextId::none()))
  assert_eq(scene.drain_retired_shaped_texts(), [])
  assert_true(scene.set_shaped_text(second, id))
  scene.dispose()
  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [id])
  assert_eq(scene.drain_retired_shaped_texts(), [])
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}

///|
test "shaped text: FIFO follows the final release after repeated reacquisition" {
  let rt = @delta.Runtime::new()
  let scene = @scene.SceneGraph::new(rt)
  let node = scene.create_node()
  let a = @primitive.ShapedTextId::from_raw(42)
  let b = @primitive.ShapedTextId::from_raw(43)
  let c = @primitive.ShapedTextId::from_raw(44)
  for cycles in [1, 4096] {
    assert_true(scene.set_shaped_text(node, a))
    for _ in 0..<cycles {
      assert_true(scene.set_shaped_text(node, b))
      assert_true(scene.set_shaped_text(node, a))
    }
    assert_eq(scene.retired_shaped_text_count(), 1)
    assert_true(scene.set_shaped_text(node, c))
    assert_eq(scene.drain_retired_shaped_texts(), [b, a])
    assert_true(scene.set_shaped_text(node, @primitive.ShapedTextId::none()))
    assert_true(scene.set_shaped_text(node, @primitive.ShapedTextId::none()))
    assert_eq(scene.drain_retired_shaped_texts(), [c])
  }
  scene.dispose()
  assert_eq(scene.drain_retired_shaped_texts(), [])
  assert_true(scene.diagnostics().is_strictly_clean())
  assert_true(rt.diagnostics().is_clean())
}
