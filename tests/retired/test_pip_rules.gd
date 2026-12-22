extends GdUnitTestSuite
## PipRules: variable-zoom wheel steps map to sandbox-style zooms, the lens
## swaps pip/mask, and plain optics ignore the wheel while aiming (Task 4).
## ScopeRules.pip_visible gates the viewport on a full raise without the
## flipped secondary sight.


func test_pip_fov_steps() -> void:
	assert_float(PipRules.fov_for_step(1)).is_greater(0.0)
	assert_float(PipRules.fov_for_step(2)).is_less(PipRules.fov_for_step(1))
	assert_float(PipRules.fov_for_step(3)).is_less(PipRules.fov_for_step(2))


func test_pip_fov_clamps_out_of_range_steps() -> void:
	assert_float(PipRules.fov_for_step(0)).is_equal(PipRules.fov_for_step(1))
	assert_float(PipRules.fov_for_step(9)).is_equal(PipRules.fov_for_step(3))


func test_pip_lens_material() -> void:
	assert_str(String(PipRules.lens_material(true))).is_equal("pip")
	assert_str(String(PipRules.lens_material(false))).is_equal("mask")


func test_plain_wheel_does_nothing_while_aiming() -> void:
	assert_int(PipRules.wheel_zoom_step(0, false)).is_equal(0)
	assert_int(PipRules.wheel_zoom_step(2, false)).is_equal(0)


func test_variable_wheel_clamps_to_steps() -> void:
	assert_int(PipRules.wheel_zoom_step(0, true)).is_equal(1)
	assert_int(PipRules.wheel_zoom_step(2, true)).is_equal(2)
	assert_int(PipRules.wheel_zoom_step(9, true)).is_equal(3)


func test_pip_visible_needs_full_raise_and_no_secondary_flip() -> void:
	assert_bool(ScopeRules.pip_visible(1.0, true, false)).is_true()
	assert_bool(ScopeRules.pip_visible(0.9, true, false)).is_false()
	assert_bool(ScopeRules.pip_visible(1.0, false, false)).is_false()
	assert_bool(ScopeRules.pip_visible(1.0, true, true)).is_false()
