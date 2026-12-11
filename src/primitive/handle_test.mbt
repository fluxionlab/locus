///|
test "ShapedTextId sentinel, negative normalization, Eq/Hash/Debug" {
  let none = @primitive.ShapedTextId::none()
  assert_true(none.is_none())
  assert_false(none.is_valid())
  assert_eq(none.to_raw(), 0)

  // All <= 0 values normalize to the canonical none() sentinel
  let z = @primitive.ShapedTextId::from_raw(0)
  let neg1 = @primitive.ShapedTextId::from_raw(-1)
  let neg_min = @primitive.ShapedTextId::from_raw(-2147483648)
  assert_eq(z, none)
  assert_eq(neg1, none)
  assert_eq(neg_min, none)
  assert_eq(neg1.to_raw(), 0)
  assert_eq(neg_min.to_raw(), 0)
  assert_true(neg_min.is_none())
  assert_false(neg_min.is_valid())

  // Valid positive handles roundtrip cleanly
  let a = @primitive.ShapedTextId::from_raw(1)
  let b = @primitive.ShapedTextId::from_raw(42)
  let max_id = @primitive.ShapedTextId::from_raw(2147483647)
  assert_true(a.is_valid())
  assert_false(a.is_none())
  assert_eq(a.to_raw(), 1)
  assert_eq(b.to_raw(), 42)
  assert_eq(max_id.to_raw(), 2147483647)
  assert_not_eq(a, b)
  assert_not_eq(a, none)

  // Hash & Eq consistency in Map (including normalized negative keys)
  let map : Map[@primitive.ShapedTextId, String] = Map([])
  map[none] = "empty"
  map[a] = "first"
  map[max_id] = "max"
  assert_eq(map.get(neg1), Some("empty"))
  assert_eq(map.get(neg_min), Some("empty"))
  assert_eq(map.get(@primitive.ShapedTextId::from_raw(1)), Some("first"))
  assert_eq(map.get(max_id), Some("max"))
  assert_eq(map.get(b), None)

  // Debug derivation works
  let dbg = @debug.to_string(b)
  assert_true(dbg.length() > 0)
}

///|
test "ImageId sentinel, negative normalization, Eq/Hash/Debug" {
  let none = @primitive.ImageId::none()
  assert_true(none.is_none())
  assert_false(none.is_valid())
  assert_eq(none.to_raw(), 0)

  let z = @primitive.ImageId::from_raw(0)
  let neg1 = @primitive.ImageId::from_raw(-1)
  let neg_min = @primitive.ImageId::from_raw(-2147483648)
  assert_eq(z, none)
  assert_eq(neg1, none)
  assert_eq(neg_min, none)
  assert_eq(neg1.to_raw(), 0)
  assert_eq(neg_min.to_raw(), 0)
  assert_true(neg1.is_none())
  assert_false(neg1.is_valid())

  let img1 = @primitive.ImageId::from_raw(7)
  let img_max = @primitive.ImageId::from_raw(2147483647)
  assert_true(img1.is_valid())
  assert_false(img1.is_none())
  assert_eq(img1.to_raw(), 7)
  assert_eq(img_max.to_raw(), 2147483647)
  assert_not_eq(img1, img_max)
  assert_not_eq(img1, none)

  let cache : Map[@primitive.ImageId, Int32] = Map([])
  cache[none] = 0
  cache[img1] = 70
  cache[img_max] = 99
  assert_eq(cache.get(neg_min), Some(0))
  assert_eq(cache.get(@primitive.ImageId::from_raw(7)), Some(70))
  assert_eq(cache.get(img_max), Some(99))
  assert_eq(cache.get(@primitive.ImageId::from_raw(8)), None)

  let dbg = @debug.to_string(img1)
  assert_true(dbg.length() > 0)
}
