extends GdUnitTestSuite
## The slide kick math: full travel on a shot, exponential recovery, lock-open hold.


func test_a_shot_kicks_the_full_travel() -> void:
	assert_float(ViewmodelSlideRules.on_shot(-0.035)).is_equal(-0.035)


func test_recovery_eases_back_to_battery() -> void:
	var offset: float = ViewmodelSlideRules.recover(-0.035, -0.035, 2.0, 0.25, false)
	assert_float(offset).is_between(-0.035, 0.0)
	assert_float(ViewmodelSlideRules.recover(offset, -0.035, 2.0, 10.0, false)).is_equal(0.0)


func test_a_locked_open_slide_stays_back() -> void:
	assert_float(ViewmodelSlideRules.recover(-0.01, -0.035, 2.0, 1.0, true)).is_equal(-0.035)


func test_a_spent_slide_settles_exactly() -> void:
	assert_float(ViewmodelSlideRules.recover(-0.0004, -0.035, 2.0, 1.0, false)).is_equal(0.0)
