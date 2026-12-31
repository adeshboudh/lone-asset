extends GdUnitTestSuite

const SETTINGS: BulletSettings = preload("res://data/weapons/bullets.tres")


func test_a_bullet_falls_and_slows_down() -> void:
	var after: Vector3 = BulletRules.fly(Vector3(0.0, 0.0, -800.0), 9.81, 0.0012, 0.1)
	assert_float(after.y).is_equal_approx(-0.981, 0.001)
	assert_float(-after.z).is_between(700.0, 799.0)


func test_drop_grows_faster_than_distance() -> void:
	var near: float = BulletRules.drop(100.0, 715.0, 9.81, 0.0014)
	var far: float = BulletRules.drop(300.0, 715.0, 9.81, 0.0014)
	assert_float(near).is_between(0.09, 0.15)
	assert_float(far).is_greater(near * 9.0)


func test_a_zeroed_shot_flown_tick_by_tick_meets_the_aim_line_at_its_distance() -> void:
	for id: String in ["7.62x39", "9x19", "9x39", "7.62x54R"]:
		var round: CaliberDefinition = SETTINGS.caliber(id)
		var velocity: Vector3 = round.muzzle_velocity * BulletRules.zeroed(
			Vector3.FORWARD, round.zero_m, round.muzzle_velocity, SETTINGS.gravity, round.drag_per_m)
		var at: Vector3 = Vector3.ZERO
		while -at.z < round.zero_m:
			var after: Vector3 = BulletRules.fly(velocity, SETTINGS.gravity, round.drag_per_m, 1.0 / 60.0)
			at += (velocity + after) * 0.5 / 60.0
			velocity = after
		assert_float(at.y).override_failure_message(id).is_equal_approx(0.0, 0.04)


func test_passing_is_only_past_the_listener_and_near() -> void:
	var ear: Vector3 = Vector3(0.0, 1.0, -5.0)
	assert_vector(BulletRules.passed_at(Vector3.ZERO, Vector3(0, 0, -10), ear, 3.0)).is_equal_approx(Vector3(0, 0, -5), Vector3.ONE * 0.001)
	assert_vector(BulletRules.passed_at(Vector3.ZERO, Vector3(0, 0, -4), ear, 3.0)).is_equal(Vector3.INF)
	assert_vector(BulletRules.passed_at(Vector3.ZERO, Vector3(0, 0, -10), ear, 0.5)).is_equal(Vector3.INF)


func test_every_gun_names_a_known_calibre_and_can_pass_something() -> void:
	for id: String in Loadout.GUNS:
		var data: WeaponData = load(Loadout.GUNS[id]["data"])
		assert_object(SETTINGS.caliber(data.caliber)).override_failure_message("%s: %s" % [id, data.caliber]).is_not_same(SETTINGS.default_caliber)
		assert_int(data.penetration).is_greater(0)


func test_debris_leans_the_way_the_bullet_went() -> void:
	var away: Vector3 = ImpactRules.debris_direction(Vector3(1.0, -1.0, 0.0), Vector3.UP)
	assert_float(away.x).is_greater(0.1)
	assert_float(away.y).is_greater(0.1)
	assert_vector(ImpactRules.debris_direction(Vector3.ZERO, Vector3.UP)).is_equal(Vector3.UP)


func test_every_surface_sound_is_in_the_bank() -> void:
	var table: SurfaceTable = load("res://data/surfaces/surface_table.tres")
	for surface: SurfaceDefinition in table.surfaces:
		if surface.impact_sound == &"":
			continue
		assert_bool(Audio.bank.has_sound(surface.impact_sound)).override_failure_message(surface.id).is_true()
