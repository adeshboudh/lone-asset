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
	await _ticks(5)
	assert_bool(walker.is_dead).is_true()
	assert_str(clips.assigned_animation).is_equal("death")


func _go(to: Vector3) -> void:
	_controller.global_position = to
	_controller.velocity = Vector3.ZERO
	await _ticks(6)
	await get_tree().process_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
