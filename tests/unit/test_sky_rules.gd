extends GdUnitTestSuite
## SkyRules: where sun and moon are painted, and how cloudy it is (pure logic).


func test_angles_lead_back_to_the_same_direction_in_the_sky() -> void:
	for to_sun: Vector3 in [Vector3(0.32, 0.77, 0.56), Vector3(-0.6, 0.1, -0.4), Vector3(0.0, -0.5, 1.0)]:
		var place: Vector2 = SkyRules.angles(to_sun)
		assert_vector(TOD_Math.spherical_to_cartesian(place.x, place.y)).is_equal_approx(to_sun.normalized(), Vector3.ONE * 0.001)


func test_the_sun_sinks_below_the_horizon_as_night_comes() -> void:
	var day: float = deg_to_rad(40.0)
	var night: float = deg_to_rad(140.0)
	assert_float(SkyRules.sun_angle(day, night, 0.0)).is_equal_approx(day, 0.001)
	assert_float(SkyRules.sun_angle(day, night, 0.5)).is_equal_approx(deg_to_rad(90.0), 0.001)
	assert_float(SkyRules.sun_angle(day, night, 1.0)).is_equal_approx(night, 0.001)


func test_cloud_strength_goes_from_clear_to_overcast() -> void:
	assert_float(SkyRules.cloud_cover(0.0)).is_equal(0.0)
	assert_float(SkyRules.cloud_cover(1.0)).is_less(SkyRules.cloud_cover(4.0))
	assert_float(SkyRules.cloud_cover(9.0)).is_equal_approx(0.9, 0.001)
