extends GdUnitTestSuite
## SettingsRules (pure logic).


func test_sensitivity_is_clamped() -> void:
	assert_float(SettingsRules.clamp_sensitivity(0.0)).is_equal(SettingsRules.SENSITIVITY_MIN)
	assert_float(SettingsRules.clamp_sensitivity(99.0)).is_equal(SettingsRules.SENSITIVITY_MAX)


func test_standard_sensitivity_is_the_shooter_baseline() -> void:
	var look: Vector2 = SettingsRules.look_degrees(Vector2(1000.0, -500.0), SettingsRules.SENSITIVITY_STANDARD)
	assert_vector(look).is_equal_approx(Vector2(22.0, -11.0), Vector2(0.001, 0.001))
	assert_float(SettingsRules.look_degrees(Vector2(1000.0, 0.0), 0.5).x).is_equal_approx(11.0, 0.001)


func test_typed_sensitivity_is_parsed() -> void:
	assert_float(SettingsRules.parse_sensitivity(" 0.35 ", 1.0)).is_equal_approx(0.35, 0.0001)
	assert_float(SettingsRules.parse_sensitivity("0,35", 1.0)).is_equal_approx(0.35, 0.0001)
	assert_float(SettingsRules.parse_sensitivity("0", 1.0)).is_equal(SettingsRules.SENSITIVITY_MIN)
	assert_float(SettingsRules.parse_sensitivity("999", 1.0)).is_equal(SettingsRules.SENSITIVITY_MAX)
	for bad: String in ["", "fast", "1.2.3", "nan", "inf"]:
		assert_float(SettingsRules.parse_sensitivity(bad, 0.7)).is_equal(0.7)


func test_zero_volume_is_silent_and_full_volume_is_zero_db() -> void:
	assert_float(SettingsRules.volume_db(0.0)).is_equal(-80.0)
	assert_float(SettingsRules.volume_db(1.0)).is_equal_approx(0.0, 0.001)
	assert_float(SettingsRules.volume_db(0.5)).is_equal_approx(-6.02, 0.05)


func test_invert_flips_only_the_vertical_look() -> void:
	assert_float(SettingsRules.look_y(3.0, false)).is_equal(3.0)
	assert_float(SettingsRules.look_y(3.0, true)).is_equal(-3.0)
