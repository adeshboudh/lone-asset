extends GdUnitTestSuite

const Action := ReloadRules.Action


func test_magazine_gun() -> void:
	# Empty: reloads by itself. With rounds left, only when asked. Never without a spare magazine.
	assert_int(ReloadRules.next_action(false, 0, false, 30, 30, false)).is_equal(Action.RELOAD)
	assert_int(ReloadRules.next_action(false, 0, true, 30, 30, false)).is_equal(Action.NONE)
	assert_int(ReloadRules.next_action(false, 12, true, 30, 30, false)).is_equal(Action.NONE)
	assert_int(ReloadRules.next_action(false, 12, true, 30, 30, true)).is_equal(Action.RELOAD)
	# Not for a full magazine, and not for a spare with fewer rounds.
	assert_int(ReloadRules.next_action(false, 30, true, 30, 30, true)).is_equal(Action.NONE)
	assert_int(ReloadRules.next_action(false, 12, true, 30, 5, true)).is_equal(Action.NONE)
	assert_int(ReloadRules.next_action(false, 0, false, 30, 0, true)).is_equal(Action.NONE)


func test_manual_gun() -> void:
	# After a shot the next round is chambered without a key, also with no spare rounds left.
	assert_int(ReloadRules.next_action(true, 4, false, 5, 0, false)).is_equal(Action.CYCLE)
	assert_int(ReloadRules.next_action(true, 0, false, 5, 60, false)).is_equal(Action.LOAD)
	assert_int(ReloadRules.next_action(true, 3, true, 5, 60, false)).is_equal(Action.NONE)
	assert_int(ReloadRules.next_action(true, 3, true, 5, 60, true)).is_equal(Action.LOAD)
	assert_int(ReloadRules.next_action(true, 5, true, 5, 60, true)).is_equal(Action.NONE)
	assert_int(ReloadRules.next_action(true, 0, false, 5, 0, false)).is_equal(Action.NONE)
