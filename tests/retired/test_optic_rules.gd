extends GdUnitTestSuite
## OpticRules: aim offset picks the fitted optic height else the iron height,
## the rail slide clamps to the attachment's [rail_min_m, rail_max_m] (Task 3).


func test_rtv_task3_rail_clamps_at_max() -> void:
	assert_float(OpticRules.clamp_rail(9.0, 0.11, 0.24)).is_equal(0.24)


func test_rtv_task3_rail_clamps_at_min() -> void:
	assert_float(OpticRules.clamp_rail(-1.0, 0.11, 0.24)).is_equal(0.11)


func test_rtv_task3_rail_passes_middle_through() -> void:
	assert_float(OpticRules.clamp_rail(0.15, 0.11, 0.24)).is_equal(0.15)


func test_rtv_task3_aim_offset_uses_optic_height() -> void:
	assert_float(OpticRules.aim_offset(0.077, 0.05, true)).is_equal(0.077)


func test_rtv_task3_aim_offset_falls_back_to_irons() -> void:
	assert_float(OpticRules.aim_offset(0.077, 0.05, false)).is_equal(0.05)


func test_rtv_task3_rail_step_moves_one_tick() -> void:
	assert_float(OpticRules.rail_step(0.11, 1, 0.11, 0.24)).is_equal_approx(0.12, 0.0001)
	assert_float(OpticRules.rail_step(0.12, -1, 0.11, 0.24)).is_equal_approx(0.11, 0.0001)


func test_rtv_task3_rail_step_clamps_at_ends() -> void:
	assert_float(OpticRules.rail_step(0.24, 1, 0.11, 0.24)).is_equal(0.24)
	assert_float(OpticRules.rail_step(0.11, -1, 0.11, 0.24)).is_equal(0.11)
