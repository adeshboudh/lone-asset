extends GdUnitTestSuite


func test_the_fullest_magazine_is_taken() -> void:
	assert_int(AmmoRules.fullest([5, 30, 12])).is_equal(1)
	assert_int(AmmoRules.best_spare([5, 30, 12])).is_equal(30)
	assert_int(AmmoRules.fullest([])).is_equal(-1)
	assert_int(AmmoRules.best_spare([])).is_equal(0)


func test_distribute_keeps_every_round() -> void:
	var full: Dictionary = AmmoRules.distribute(121, 30, 3)
	assert_dict(full).is_equal({"chamber": true, "amount": 30, "magazines": [30, 30, 30], "loose": 0})
	assert_dict(AmmoRules.distribute(45, 30, 3)).is_equal({"chamber": true, "amount": 30, "magazines": [14], "loose": 0})
	assert_dict(AmmoRules.distribute(66, 5, 0)).is_equal({"chamber": true, "amount": 5, "magazines": [], "loose": 60})
	assert_dict(AmmoRules.distribute(0, 30, 3)).is_equal({"chamber": false, "amount": 0, "magazines": [], "loose": 0})
	assert_int(AmmoRules.total(30, true, [14], 0)).is_equal(45)


func test_a_share_never_adds_rounds() -> void:
	assert_int(AmmoRules.rounds_of(1.0, 121)).is_equal(121)
	assert_int(AmmoRules.rounds_of(0.5, 121)).is_equal(60)
	assert_int(AmmoRules.rounds_of(1.0 / 121.0, 66)).is_equal(0)
	for rounds: int in 122:
		assert_int(AmmoRules.rounds_of(rounds / 121.0, 121)).is_equal(rounds)
