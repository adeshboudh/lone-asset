extends GdUnitTestSuite
## InspectRules: when an inspect/ammo-check may start and how long each action lasts (Task 2).


func test_inspect_blocked_while_reloading() -> void:
	assert_bool(InspectRules.can_start(true, false, false)).is_false()


func test_inspect_blocked_while_inspecting_or_swapping() -> void:
	assert_bool(InspectRules.can_start(false, true, false)).is_false()
	assert_bool(InspectRules.can_start(false, false, true)).is_false()


func test_inspect_allowed_when_idle() -> void:
	assert_bool(InspectRules.can_start(false, false, false)).is_true()


func test_inspect_durations() -> void:
	assert_float(InspectRules.duration(&"inspect")).is_equal(2.5)
	assert_float(InspectRules.duration(&"check")).is_equal(1.2)
	assert_float(InspectRules.duration(&"clear")).is_equal(1.2)


func test_inspect_unknown_action_has_no_duration() -> void:
	assert_float(InspectRules.duration(&"reload")).is_equal(0.0)
