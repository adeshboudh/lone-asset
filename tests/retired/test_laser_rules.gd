extends GdUnitTestSuite
## LaserRules: the L key flips a fitted laser's beam, silent to ballistics
## (Task 5). Pure: the Weapon node applies the result to the viewmodel.


func test_rtv_task5_laser_toggles_on_press() -> void:
	assert_bool(LaserRules.toggled(false, true)).is_true()


func test_rtv_task5_laser_toggles_off_on_press() -> void:
	assert_bool(LaserRules.toggled(true, true)).is_false()


func test_rtv_task5_laser_holds_without_press() -> void:
	assert_bool(LaserRules.toggled(false, false)).is_false()
	assert_bool(LaserRules.toggled(true, false)).is_true()
