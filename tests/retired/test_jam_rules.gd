extends GdUnitTestSuite
## JamRules: condition loss and the jam gate (Task 1).


func test_jam_blocks_below_threshold() -> void:
	assert_bool(JamRules.is_jammed(49.9, 50.0)).is_true()


func test_jam_allows_at_threshold() -> void:
	assert_bool(JamRules.is_jammed(50.0, 50.0)).is_false()
	assert_bool(JamRules.is_jammed(100.0, 50.0)).is_false()


func test_roll_never_fires_at_full_condition() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i: int in 50:
		assert_bool(JamRules.roll(100.0, rng)).is_false()


func test_roll_fires_sometimes_below_full() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var hits: int = 0
	for i: int in 200:
		if JamRules.roll(90.0, rng):
			hits += 1
	assert_bool(hits > 0).is_true()
	assert_bool(hits < 100).is_true()


func test_on_shot_drops_by_one_or_holds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var lowered: bool = false
	var held: bool = false
	for i: int in 200:
		var next: float = JamRules.on_shot(90.0, rng)
		if next < 90.0:
			lowered = true
			assert_float(next).is_equal(90.0 - 1.0)
		else:
			held = true
			assert_float(next).is_equal(90.0)
	assert_bool(lowered).is_true()
	assert_bool(held).is_true()


func test_on_shot_never_goes_below_zero() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for i: int in 20:
		assert_bool(JamRules.on_shot(0.0, rng) >= 0.0).is_true()
