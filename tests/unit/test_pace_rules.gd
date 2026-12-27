extends GdUnitTestSuite


func test_step_rate() -> void:
	assert_float(PaceRules.step_rate(2.5, 2.5)).is_equal(1.0)
	assert_float(PaceRules.step_rate(10.0, 2.5)).is_equal(2.0)
	assert_float(PaceRules.step_rate(0.0, 2.5)).is_equal(0.0)


func test_pose_spring_eases_in_and_out() -> void:
	var value: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	var target: Vector3 = Vector3(1.0, -2.0, 0.0)
	var moves: Array[float] = []
	for i: int in 60:
		var step: Array[Vector3] = AdsRules.spring_vector(value, velocity, target, AdsRules.spring_omega(0.28), 1.0 / 60.0)
		moves.append(value.distance_to(step[0]))
		value = step[0]
		velocity = step[1]
		if i == 16:
			assert_float(value.x).is_between(0.92, 0.98)
		assert_float(value.x).is_less_equal(1.0)
	# Slow start, fast middle, slow end.
	assert_float(moves[0]).is_less(moves[3])
	assert_float(moves[15]).is_less(moves[3])
	assert_vector(value).is_equal_approx(target, Vector3.ONE * 0.001)
