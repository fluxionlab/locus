///|
priv struct StressRng {
  mut state : UInt32
}

///|
fn StressRng::new(seed : UInt32) -> StressRng {
  { state: if seed == 0U { 0x9E3779B9U } else { seed }, }
}

///|
fn StressRng::next_u32(self : StressRng) -> UInt32 {
  let mut x = self.state
  x = x ^ (x << 13)
  x = x ^ (x >> 17)
  x = x ^ (x << 5)
  self.state = x
  x
}

///|
fn StressRng::next_int(self : StressRng, bound : Int32) -> Int32 {
  if bound <= 1 {
    return 0
  }
  (self.next_u32() % bound.reinterpret_as_uint()).reinterpret_as_int()
}

///|
fn StressRng::next_double(self : StressRng, max_val : Double) -> Double {
  let v = (self.next_u32() % 10000U).reinterpret_as_int().to_double() / 10000.0
  v * max_val
}

///|
fn drain_and_verify_retired(
  scene : @locus.SceneGraph,
  retired_seen : Map[Int32, Bool],
  allocated_shaped : Int32,
) -> Int32 raise {
  let drained = scene.drain_retired_shaped_texts()
  for sid in drained {
    let raw = sid.to_raw()
    assert_true(raw >= 1 && raw <= allocated_shaped)
    assert_false(retired_seen.contains(raw))
    retired_seen.set(raw, true)
  }
  assert_eq(scene.retired_shaped_text_count(), 0)
  drained.length()
}

///|
test "parity stress: 2048 deterministic rounds of mixed scopes, deep trees, RxList, bindings, ShapedTextId, capture unload, Wire & triple diagnostics clean" {
  let rt = @delta.Runtime::new()
  let vsync = @delta.QueueScheduler::new()
  let scene = @locus.scene_graph(rt)
  let router = @locus.pointer_router(rt)
  let enc = @locus.wire_encoder(capacity=2048)
  let viewport = @locus.Rect::new(0.0, 0.0, 1920.0, 1080.0)
  let rng = StressRng::new(0x51A7C0DEU)

  // Pools of active dynamic resources (bounded size, high churn).
  let scopes : Array[@delta.OwnerScope] = []
  let nodes : Array[@locus.SceneNodeId] = []
  let list_containers : Array[
    (@locus.SceneNodeId, @delta.RxList[@locus.SceneNodeId], @delta.OwnerScope),
  ] = []
  let listener_handles : Array[@locus.ListenerHandle] = []

  // Shared reactive atoms owned by a long-lived session scope (disposed at end).
  let session_scope = rt.create_scope()
  let shared_hue = session_scope.with_scope(() => @delta.atom(rt, 0))
  let shared_dx = session_scope.with_scope(() => @delta.atom(rt, 0.0))
  let shared_flag = session_scope.with_scope(() => @delta.atom(rt, true))
  let shared_visual = session_scope.with_scope(() => {
    @delta.computed(rt, () => {
      let h = shared_hue.get() % 200
      @locus.NodeVisual::from_box(
        @locus.BoxVisual::solid(
          @locus.Color::from_rgb8(40 + h, 100 + h / 2, 220 - h / 2),
          radii=@locus.CornerRadii::uniform(4.0),
        ),
      )
    })
  })

  // Exact 1-to-1 ShapedTextId allocation & retirement tracking.
  let mut next_shaped_raw : Int32 = 1
  let mut allocated_shaped : Int32 = 0
  let mut retired_shaped : Int32 = 0
  let retired_seen : Map[Int32, Bool] = Map([])
  let mut cycle_rejections : Int32 = 0
  let mut capture_unloads : Int32 = 0
  let mut rx_list_ops : Int32 = 0
  let mut frames_encoded : Int32 = 0
  let mut callback_hits : Int32 = 0

  let total_rounds : Int32 = 2048
  let mut rounds_executed : Int32 = 0

  for round = 0; round < total_rounds; round = round + 1 {
    rounds_executed = rounds_executed + 1

    // Keep at least 2 active dynamic scopes (including parent/child nested scopes).
    if scopes.length() < 4 || (scopes.length() < 16 && rng.next_int(5) == 0) {
      let new_scope = if scopes.length() > 0 && rng.next_int(2) == 0 {
        let parent_scope = scopes[rng.next_int(scopes.length())]
        if parent_scope.is_alive() {
          parent_scope.with_scope(() => rt.create_scope())
        } else {
          rt.create_scope()
        }
      } else {
        rt.create_scope()
      }
      scopes.push(new_scope)
    }

    // Pick a live scope for this round.
    let active_scope = scopes[rng.next_int(scopes.length())]
    let op_kind = rng.next_int(10)

    if op_kind == 0 || op_kind == 1 {
      // Create deep scene node (depth 1..5) with optional ShapedTextId and reactive bindings.
      if nodes.length() < 44 && active_scope.is_alive() {
        let x = rng.next_double(1600.0)
        let y = rng.next_double(900.0)
        let w = 24.0 + rng.next_double(160.0)
        let h = 20.0 + rng.next_double(100.0)
        let visual = if rng.next_int(3) == 0 {
          @locus.NodeVisual::from_text_run(
            @locus.TextRunVisual::new(@locus.Color::white()),
          )
        } else if rng.next_int(2) == 0 {
          @locus.NodeVisual::from_box(
            @locus.BoxVisual::solid(
              @locus.Color::from_rgb8(
                50 + rng.next_int(180),
                60 + rng.next_int(160),
                90 + rng.next_int(140),
              ),
              radii=@locus.CornerRadii::uniform(6.0),
              shadows=[
                @locus.BoxShadow::new(
                  @locus.Vec2::new(2.0, 4.0),
                  8.0,
                  1.0,
                  @locus.Color::from_rgba(0.0, 0.0, 0.0, 0.25),
                ),
              ],
            ),
          )
        } else {
          @locus.NodeVisual::container(
            clip=@locus.ClipShape::rect(@locus.Rect::new(0.0, 0.0, w, h)),
          )
        }
        let node = scene.create_node(
          visual~,
          rect=@locus.Rect::new(x, y, w, h),
          z_index=rng.next_int(5) - 2,
          scope=active_scope,
        )
        // Pick parent (either root or existing live node for deep nesting up to 5 levels).
        let mut parent = scene.root()
        if nodes.length() > 0 && rng.next_int(3) != 0 {
          let cand = nodes[rng.next_int(nodes.length())]
          if scene.contains(cand) && scene.ancestors(cand).length() < 5 {
            parent = cand
          }
        }
        if scene.append_child(parent, node) {
          nodes.push(node)
          if rng.next_int(2) == 0 {
            let sid = @locus.ShapedTextId::from_raw(next_shaped_raw)
            if scene.set_shaped_text(node, sid) {
              next_shaped_raw = next_shaped_raw + 1
              allocated_shaped = allocated_shaped + 1
            }
          }
          // Attach reactive closure bindings (mixing sync and QueueScheduler).
          if rng.next_int(2) == 0 {
            ignore(
              scene.bind_visual(
                node,
                () => shared_visual.get(),
                scheduler=vsync,
                scope=active_scope,
              ),
            )
          }
          if rng.next_int(3) == 0 {
            ignore(
              scene.bind_local_transform(
                node,
                () => @locus.Transform2D::translate(shared_dx.get(), 0.0),
                scope=active_scope,
              ),
            )
          }
        }
      }
    } else if op_kind == 2 {
      // Overwrite existing reactive bindings or unbind to stress effect disposal without leaks.
      if nodes.length() > 0 && active_scope.is_alive() {
        let target = nodes[rng.next_int(nodes.length())]
        if scene.contains(target) {
          let local_atom = active_scope.with_scope(() => {
            @delta.atom(rt, rng.next_int(100))
          })
          let local_comp = active_scope.with_scope(() => {
            @delta.computed(rt, () => {
              let v = local_atom.get() + shared_hue.get()
              @locus.NodeVisual::from_box(
                @locus.BoxVisual::solid(
                  @locus.Color::from_rgb8(30 + v % 200, 90, 180),
                ),
              )
            })
          })
          ignore(
            scene.bind_visual(
              target,
              () => local_comp.get(),
              scheduler=vsync,
              scope=active_scope,
            ),
          )
          ignore(
            scene.bind_visible(
              target,
              () => shared_flag.get(),
              scope=active_scope,
            ),
          )
          ignore(
            scene.bind_z_index(
              target,
              () => local_atom.get() % 7 - 3,
              scope=active_scope,
            ),
          )
          ignore(
            scene.bind_scroll_offset(
              target,
              () => @locus.Vec2::new(shared_dx.get(), 0.0),
              scheduler=vsync,
              scope=active_scope,
            ),
          )
          if rng.next_int(3) == 0 {
            ignore(scene.unbind_visible(target))
            ignore(scene.unbind_z_index(target))
          }
        }
      }
    } else if op_kind == 3 {
      // Reparent node & explicitly test illegal cycle rejection (ancestor into own descendant).
      if nodes.length() >= 2 {
        let a = nodes[rng.next_int(nodes.length())]
        let b = nodes[rng.next_int(nodes.length())]
        if scene.contains(a) && scene.contains(b) && a != b {
          let anc_b = scene.ancestors(b)
          let mut a_is_ancestor_of_b = false
          for x in anc_b {
            if x == a {
              a_is_ancestor_of_b = true
            }
          }
          if a_is_ancestor_of_b {
            // Must strictly reject cycle!
            assert_false(scene.reparent(a, b))
            cycle_rejections = cycle_rejections + 1
          } else if scene.ancestors(b).length() < 5 {
            if scene.reparent(a, b) {
              // Immediately verify reverse cycle reparent(b, a) is rejected!
              assert_false(scene.reparent(b, a))
              cycle_rejections = cycle_rejections + 1
            }
          }
        }
      }
    } else if op_kind == 4 {
      // @delta.batch + QueueScheduler mutation + layout user_tag + ShapedTextId rotation.
      @delta.batch(rt, () => {
        shared_hue.set(round % 199)
        shared_dx.set(rng.next_double(64.0) - 32.0)
        if round % 7 == 0 {
          shared_flag.set(!shared_flag.peek())
        }
      })
      if rng.next_int(2) == 0 {
        vsync.flush()
      }
      if nodes.length() > 0 {
        let target = nodes[rng.next_int(nodes.length())]
        let sid = @locus.ShapedTextId::from_raw(next_shaped_raw)
        let ok = scene.apply_layout_by_user_tag(
          target.to_u64(),
          @locus.Rect::new(
            rng.next_double(1500.0),
            rng.next_double(800.0),
            40.0 + rng.next_double(120.0),
            24.0 + rng.next_double(80.0),
          ),
          shaped_text=sid,
        )
        if ok {
          next_shaped_raw = next_shaped_raw + 1
          allocated_shaped = allocated_shaped + 1
        }
      }
    } else if op_kind == 5 {
      // RxList bound container: create or run Splice / Reorder / SetAt / Clear.
      if list_containers.length() < 3 && active_scope.is_alive() {
        let lscope = active_scope.with_scope(() => rt.create_scope())
        let container = scene.create_node(
          visual=@locus.NodeVisual::container(),
          rect=@locus.Rect::new(
            rng.next_double(1000.0),
            rng.next_double(600.0),
            300.0,
            240.0,
          ),
          scope=lscope,
        )
        if scene.append_child(scene.root(), container) {
          let init_items : Array[@locus.SceneNodeId] = []
          for k = 0; k < 3; k = k + 1 {
            let item = scene.create_node(
              visual=@locus.NodeVisual::from_box(
                @locus.BoxVisual::solid(@locus.Color::from_rgb8(80, 120, 160)),
              ),
              rect=@locus.Rect::new(0.0, k.to_double() * 28.0, 260.0, 24.0),
              scope=lscope,
            )
            init_items.push(item)
          }
          let rlist = lscope.with_scope(() => @delta.rx_list(rt, init_items))
          assert_true(
            scene.bind_children_list(
              container,
              rlist,
              scheduler=vsync,
              scope=lscope,
            ),
          )
          list_containers.push((container, rlist, lscope))
        } else {
          lscope.dispose()
        }
      } else if list_containers.length() > 0 {
        let idx = rng.next_int(list_containers.length())
        let (container, rlist, lscope) = list_containers[idx]
        if lscope.is_alive() && rlist.is_alive() && scene.contains(container) {
          let list_op = rng.next_int(4)
          let len = rlist.peek_length()
          if list_op == 0 {
            // Splice
            let new_item = scene.create_node(
              visual=@locus.NodeVisual::from_box(
                @locus.BoxVisual::solid(@locus.Color::from_rgb8(140, 100, 180)),
              ),
              rect=@locus.Rect::new(0.0, 0.0, 240.0, 24.0),
              scope=lscope,
            )
            let sid = @locus.ShapedTextId::from_raw(next_shaped_raw)
            if scene.set_shaped_text(new_item, sid) {
              next_shaped_raw = next_shaped_raw + 1
              allocated_shaped = allocated_shaped + 1
            }
            let pos = if len > 0 { rng.next_int(len) } else { 0 }
            let del = if len > 0 { rng.next_int(2) } else { 0 }
            ignore(rlist.splice(pos, del, inserted=[new_item]))
            rx_list_ops = rx_list_ops + 1
          } else if list_op == 1 && len >= 3 {
            // Reorder (3-cycle on first 3 items)
            rlist.reorder([(0, 1), (1, 2), (2, 0)])
            rx_list_ops = rx_list_ops + 1
          } else if list_op == 2 && len > 0 {
            // SetAt
            let replacement = scene.create_node(
              visual=@locus.NodeVisual::from_box(
                @locus.BoxVisual::solid(@locus.Color::from_rgb8(110, 170, 130)),
              ),
              rect=@locus.Rect::new(0.0, 10.0, 240.0, 24.0),
              scope=lscope,
            )
            rlist.set(rng.next_int(len), replacement)
            rx_list_ops = rx_list_ops + 1
          } else if list_op == 3 {
            // Clear
            rlist.clear()
            rx_list_ops = rx_list_ops + 1
          }
          vsync.flush()
        } else {
          ignore(list_containers.remove(idx))
        }
      }
    } else if op_kind == 6 || op_kind == 7 {
      // Multi-pointer 0..3 event dispatch, scoped listener registration, and drag capture + mid-capture unload.
      let pid = rng.next_int(4)
      let px = rng.next_double(1800.0)
      let py = rng.next_double(1000.0)
      let pos = @locus.Vec2::new(px, py)

      if nodes.length() > 0 && active_scope.is_alive() && rng.next_int(2) == 0 {
        let target = nodes[rng.next_int(nodes.length())]
        if scene.contains(target) {
          let ev_kind = match rng.next_int(7) {
            0 => @locus.PointerEventKind::Down
            1 => @locus.PointerEventKind::Move
            2 => @locus.PointerEventKind::Up
            3 => @locus.PointerEventKind::Wheel
            4 => @locus.PointerEventKind::Cancel
            5 => @locus.PointerEventKind::Enter
            _ => @locus.PointerEventKind::Leave
          }
          let h = router.on(
            target,
            ev_kind,
            fn(_ctx) { callback_hits = callback_hits + 1 },
            scope=active_scope,
          )
          if listener_handles.length() < 64 {
            listener_handles.push(h)
          }
        }
      }

      if listener_handles.length() > 24 && rng.next_int(3) == 0 {
        let h_idx = rng.next_int(listener_handles.length())
        let h = listener_handles.remove(h_idx)
        ignore(router.off(h))
      }

      match rng.next_int(6) {
        0 =>
          ignore(
            router.dispatch(
              scene,
              @locus.PointerInput::move_to(pos, pointer_id=pid),
            ),
          )
        1 => {
          let res = router.dispatch(
            scene,
            @locus.PointerInput::down(
              pos,
              pointer_id=pid,
              button=@locus.MouseButton::Left,
            ),
          )
          match res.target() {
            Some(t) => ignore(router.set_pointer_capture(pid, t))
            None =>
              if nodes.length() > 0 {
                let cand = nodes[rng.next_int(nodes.length())]
                if scene.contains(cand) {
                  ignore(router.set_pointer_capture(pid, cand))
                }
              }
          }
        }
        2 =>
          ignore(
            router.dispatch(
              scene,
              @locus.PointerInput::wheel(pos, 0.0, -24.0, pointer_id=pid),
            ),
          )
        3 =>
          ignore(
            router.dispatch(
              scene,
              @locus.PointerInput::up(
                pos,
                pointer_id=pid,
                button=@locus.MouseButton::Left,
              ),
            ),
          )
        4 =>
          ignore(
            router.dispatch(
              scene,
              @locus.PointerInput::cancel(world_pos=pos, pointer_id=pid),
            ),
          )
        _ =>
          // Mid-capture node unload stress!
          match router.captured_node(pid) {
            Some(cap_node) => {
              if scene.remove_node(cap_node) {
                capture_unloads = capture_unloads + 1
              }
              ignore(
                router.dispatch(
                  scene,
                  @locus.PointerInput::move_to(pos, pointer_id=pid),
                ),
              )
            }
            None => ignore(router.pointer_leave_viewport(scene, pid))
          }
      }
    } else if op_kind == 8 {
      // Remove a random node directly.
      if nodes.length() > 0 {
        let idx = rng.next_int(nodes.length())
        let n = nodes.remove(idx)
        ignore(scene.remove_node(n))
      }
      // Dispose a dynamic OwnerScope (potentially with nested child scopes, nodes, bindings, RxLists, and router listeners).
    } else if scopes.length() > 2 {
      let idx = rng.next_int(scopes.length())
      let s = scopes.remove(idx)
      s.dispose()
    }

    // Periodic frame render + Wire encode/decode + sync_hover every 8 rounds.
    if round % 8 == 7 {
      vsync.flush()
      let wire = @locus.render_frame_wire(scene, viewport~, encoder=enc)
      assert_eq(wire.length() % @locus.WIRE_ALIGNMENT, 0)
      match @locus.decode_frame(wire) {
        Ok(decoded) => assert_true(decoded.is_stack_balanced())
        Err(_) => fail("decode_frame failed during stress round")
      }
      frames_encoded = frames_encoded + 1
      ignore(router.sync_hover(scene))
      retired_shaped = retired_shaped +
        drain_and_verify_retired(scene, retired_seen, allocated_shaped)
    }

    // Periodic spatial invariant verification & dead-node compaction every 64 rounds.
    if round % 64 == 63 {
      assert_true(scene.validate_spatial_invariants())
      ignore(router.prune_dead_nodes(scene))
      // Compact dead nodes from test tracking pool.
      let mut i = nodes.length() - 1
      while i >= 0 {
        if !scene.contains(nodes[i]) {
          ignore(nodes.remove(i))
        }
        i = i - 1
      }
    }

    // Every 256 rounds: full pool scope flush checkpoint to verify zero mid-run leaks.
    if round % 256 == 255 {
      for s in scopes {
        s.dispose()
      }
      scopes.clear()
      for entry in list_containers {
        entry.2.dispose()
      }
      list_containers.clear()
      nodes.clear()
      listener_handles.clear()
      vsync.flush()
      ignore(scene.flush_frame(viewport~))
      ignore(router.sync_hover(scene))
      ignore(router.prune_dead_nodes(scene))
      retired_shaped = retired_shaped +
        drain_and_verify_retired(scene, retired_seen, allocated_shaped)
      assert_eq(retired_shaped, allocated_shaped)
      assert_true(scene.validate_spatial_invariants())
    }
  }

  // Final teardown after all 2,048 rounds.
  assert_eq(rounds_executed, 2048)
  assert_true(allocated_shaped >= 100)
  assert_true(frames_encoded == 256)
  assert_true(cycle_rejections > 0)
  assert_true(rx_list_ops > 0)
  assert_true(capture_unloads > 0)
  assert_true(callback_hits > 0)

  for s in scopes {
    s.dispose()
  }
  scopes.clear()
  for entry in list_containers {
    entry.2.dispose()
  }
  list_containers.clear()
  session_scope.dispose()
  vsync.clear()

  retired_shaped = retired_shaped +
    drain_and_verify_retired(scene, retired_seen, allocated_shaped)
  assert_eq(retired_shaped, allocated_shaped)
  assert_eq(scene.retired_shaped_text_count(), 0)
  assert_true(scene.validate_spatial_invariants())

  router.dispose()
  scene.dispose()
  assert_true(scene.diagnostics().is_clean())
  assert_true(router.diagnostics().is_clean())
  assert_true(rt.diagnostics().is_clean())
}
