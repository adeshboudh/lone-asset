extends GdUnitTestSuite
## The guard post in the forest: night falls on the way there, its guards patrol, and a soldier moves like its guard.

const COURSE: PackedScene = preload("res://arena/movement_course.tscn")
## Among the trees west of the post, out of every lamp's light.
const IN_THE_DARK: Vector3 = Vector3(-104.0, 2.0, 30.0)

var _course: Node3D
var _mood: NightMood
var _controller: Controller


func before_test() -> void:
	_course = COURSE.instantiate()
	add_child(_course)
	_course.get_node("Guards").process_mode = Node.PROCESS_MODE_DISABLED
	_mood = _course.get_node("NightMood")
	_controller = (_course.get_node("Core") as PlayerCore).controller
	await _ticks(5)


func after_test() -> void:
	_course.free()
	Platform.release_mouse()


func test_night_falls_outside_and_day_returns() -> void:
	var day: float = _mood.sun.light_energy
	assert_float(_mood.weight).is_equal(0.0)
	assert_bool(_mood.world.environment.fog_enabled).is_false()
	await _go(IN_THE_DARK)
	assert_float(_mood.weight).is_equal(1.0)
	assert_float(_mood.sun.light_energy).is_equal_approx(_mood.settings.moon_energy, 0.001)
	assert_bool(_mood.world.environment.fog_enabled).is_true()
	assert_float(_controller.exposure.light_level).is_less(0.2)
	await _go(Vector3(-22.0, 0.1, 20.0))
	assert_float(_mood.weight).is_equal(0.0)
	assert_float(_mood.sun.light_energy).is_equal_approx(day, 0.001)
	assert_bool(_mood.world.environment.fog_enabled).is_false()


func test_sun_and_moon_are_painted_where_the_light_comes_from() -> void:
	var sun: DirectionalLight3D = _mood.get_node("MovingSky/SunLight")
	var moon: DirectionalLight3D = _mood.get_node("MovingSky/MoonLight")
	var light: Vector3 = _mood.sun.global_basis.z
	assert_vector(sun.global_basis.z).is_equal_approx(light, Vector3.ONE * 0.01)
	await _go(IN_THE_DARK)
	assert_float(sun.global_basis.z.y).is_less(0.0)
	assert_vector(moon.global_basis.z).is_equal_approx(light, Vector3.ONE * 0.01)
	# These lamps only paint the sky; the level's own lamp lights the ground.
	assert_int(sun.sky_mode).is_equal(DirectionalLight3D.SKY_MODE_SKY_ONLY)
	assert_int(moon.sky_mode).is_equal(DirectionalLight3D.SKY_MODE_SKY_ONLY)


func test_clouds_stand_still_on_low_graphics() -> void:
	var before: int = Settings.quality
	Settings.quality = SettingsRules.Quality.LOW
	await _pictures(2)
	assert_bool(_mood.get_node("MovingSky").is_processing()).is_false()
	Settings.quality = SettingsRules.Quality.MEDIUM
	await _pictures(2)
	assert_bool(_mood.get_node("MovingSky").is_processing()).is_true()
	Settings.quality = before


func test_a_guard_walks_its_round_and_falls_when_killed() -> void:
	await _go(IN_THE_DARK)
	var people: Node = _course.get_node("ForestGate/Forest/GuardPost/People")
	var walker: Guard = people.get_node("Walker")
	for guard: Guard in [walker, people.get_node("Sentry")]:
		guard.get_node("PerceptionComponent").process_mode = Node.PROCESS_MODE_DISABLED
	var clips: AnimationPlayer = walker.find_children("*", "AnimationPlayer", true, false)[0]
	var start: Vector3 = walker.global_position
	# It waits 5 s at its first stop.
	await _ticks(60 * 8)
	assert_float(walker.global_position.distance_to(start)).is_greater(2.0)
	assert_str(clips.assigned_animation).is_equal("walk")
	walker.take_hit(1000.0, walker.global_position + Vector3.UP * 1.2, 10.0, _controller)
	assert_bool(walker.is_dead).is_true()
	await _ticks(240)
	var body: SoldierBody = walker.get_node("Soldier")
	assert_object(body.ragdoll).is_not_null()
	# It lies on the ground of the post: not standing, not sunk into it.
	var chest: Vector3 = _bone(body, SoldierMotion.CHEST)
	assert_float(chest.y - walker.global_position.y).is_between(-0.1, 0.7)
	assert_float(Vector2(chest.x - walker.global_position.x, chest.z - walker.global_position.z).length()).is_less(3.0)


func test_a_guard_in_a_fight_stands_still_to_reload_then_goes_on() -> void:
	await _go(IN_THE_DARK)
	var walker: Guard = _course.get_node("ForestGate/Forest/GuardPost/People/Walker")
	walker.get_node("PerceptionComponent").process_mode = Node.PROCESS_MODE_DISABLED
	var memory: GuardBlackboard = walker.brain.blackboard
	memory.target = _controller
	memory.last_known_position = _controller.global_position
	memory.last_contact_time = walker.time
	walker.brain.transition_to(GuardState.COMBAT)
	walker.weapon.rounds_left = 1
	walker.weapon.update(1.0, true, _controller.global_position + Vector3.UP, 0.0)
	assert_bool(walker.weapon.is_reloading).is_true()
	await _ticks(30)
	var start: Vector3 = walker.global_position
	var shots: int = walker.weapon.shots_fired
	await _ticks(60)
	assert_bool(walker.weapon.is_reloading).is_true()
	assert_int(walker.weapon.shots_fired).is_equal(shots)
	assert_float(walker.global_position.distance_to(start)).is_less(0.05)
	# Facing the player again with a full magazine, it opens fire.
	await _ticks(180)
	assert_bool(walker.weapon.is_reloading).is_false()
	assert_int(walker.weapon.shots_fired).is_greater(shots)


func _bone(body: SoldierBody, bone: StringName) -> Vector3:
	var skeleton: Skeleton3D = body.motion.get_skeleton()
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _go(to: Vector3) -> void:
	_controller.global_position = to
	_controller.velocity = Vector3.ZERO
	await _ticks(6)
	await get_tree().process_frame


func _pictures(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
