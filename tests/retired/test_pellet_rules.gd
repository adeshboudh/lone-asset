extends GdUnitTestSuite
## PelletRules: one trigger pull fans out into several rays (Task 1).


func test_pellet_six_rays() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var dirs: Array = PelletRules.directions(Vector3.FORWARD, 6, 1.0, rng)
	assert_int(dirs.size()).is_equal(6)


func test_pellet_rays_are_normalized_inside_the_cone() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var dirs: Array[Vector3] = PelletRules.directions(Vector3.FORWARD, 6, 1.0, rng)
	var limit: float = deg_to_rad(1.0) + 0.001
	for dir: Vector3 in dirs:
		assert_float(dir.length()).is_equal_approx(1.0, 0.001)
		assert_float(Vector3.FORWARD.angle_to(dir)).is_less_equal(limit)


func test_pellet_rays_are_deterministic_per_seed() -> void:
	var first_rng := RandomNumberGenerator.new()
	first_rng.seed = 7
	var second_rng := RandomNumberGenerator.new()
	second_rng.seed = 7
	var first: Array[Vector3] = PelletRules.directions(Vector3.FORWARD, 6, 1.0, first_rng)
	var second: Array[Vector3] = PelletRules.directions(Vector3.FORWARD, 6, 1.0, second_rng)
	assert_array(first).is_equal(second)


func test_pellet_single_ray_keeps_base_direction() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var dirs: Array[Vector3] = PelletRules.directions(Vector3.FORWARD, 1, 0.0, rng)
	assert_int(dirs.size()).is_equal(1)
	assert_vector(dirs[0]).is_equal_approx(Vector3.FORWARD, Vector3.ONE * 0.0001)
