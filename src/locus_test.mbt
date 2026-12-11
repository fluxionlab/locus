///|
test "workspace smoke check with @delta runtime" {
  let rt = @delta.Runtime::new()
  let scope = rt.create_scope()
  scope.with_scope(() => {
    let opacity = @delta.atom(rt, 1.0)
    assert_eq(opacity.peek(), 1.0)
  })
  scope.dispose()
  assert_eq(@locus.version(), "0.1.0")
  assert_true(rt.diagnostics().is_clean())
}
