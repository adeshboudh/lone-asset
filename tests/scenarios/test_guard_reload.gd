extends GdUnitTestSuite
## A guard's magazine runs out and is changed, and hits throw the soldier's upper body.

const SOLDIER: PackedScene = preload("res://game/ai/guard/soldier/guard_soldier.tscn")
const TARGET: Vector3 = Vector3(0.0, 1.2, -20.0)

var _guard: Guard
var _body: SoldierBody
var _clips: AnimationPlayer


func before_test() -> void:
	_guard = SOLDIER.instantiate()
	_guard.profile = load("res://data/ai/guard_default.tres")
	add_child(_guard)
	# The guard stands still: only its weapon and its looks run.
	_guard.set_physics_process(false)
	_body = _guard.get_node("Soldier")
	_clips = _body.find_children("*", "AnimationPlayer", true, false)[0]
	await _ticks(2)


func after_test() -> void:
	_guard.free()


func test_an_empty_magazine_is_changed() -> void:
	var weapon: GuardWeapon = _guard.weapon
	var size: int = _guard.profile.magazine_rounds
	assert_int(weapon.rounds_left).is_equal(size)
	for i: int in size:
		assert_int(weapon.update(1.0, true, TARGET, 0.0)).is_equal(1)
	assert_bool(weapon.is_reloading).is_true()
	assert_int(weapon.update(1.0, true, TARGET, 0.0)).is_equal(0)
	await _ticks(10)
	assert_str(_clips.assigned_animation).is_equal("reload")
	await _ticks(ceili(weapon.reload_time_s * Engine.physics_ticks_per_second) + 5)
	assert_bool(weapon.is_reloading).is_false()
	assert_int(weapon.rounds_left).is_equal(size)
	assert_int(weapon.update(1.0, true, TARGET, 0.0)).is_equal(1)


func test_a_full_magazine_is_kept() -> void:
	_guard.weapon.reload()
	assert_bool(_guard.weapon.is_reloading).is_false()


func test_a_hit_jolts_the_body_and_the_rifle_and_passes() -> void:
	var kick: Node3D = _body.motion.rifle_kick
	var skeleton: Skeleton3D = _body.motion.get_skeleton()
	var chest: int = skeleton.find_bone(SoldierMotion.CHEST)
	assert_int(chest).is_greater_equal(0)
	assert_int(skeleton.find_bone(SoldierMotion.HEAD)).is_greater_equal(0)
	var upright: Quaternion = skeleton.get_bone_global_pose(chest).basis.get_rotation_quaternion()
	# Read inside the signal: the skeleton goes back to the clip's own pose afterwards.
	var turned: Array[float] = [0.0]
	_body.motion.modification_processed.connect(func() -> void:
		var now: Quaternion = skeleton.get_bone_global_pose(chest).basis.get_rotation_quaternion()
		turned[0] = maxf(turned[0], rad_to_deg(upright.angle_to(now))))
	_guard.take_hit(10.0, Vector3(0.0, 1.2, 0.0), 10.0, _shooter())
	var most: float = 0.0
	var moved: float = 0.0
	for i: int in 20:
		await get_tree().process_frame
		most = maxf(most, _body.motion.jolt_deg())
		moved = maxf(moved, kick.transform.origin.length())
	assert_float(most).is_greater(5.0)
	assert_float(moved).is_greater(0.02)
	assert_float(turned[0]).is_greater(5.0)
	await _ticks(90)
	assert_float(_body.motion.jolt_deg()).is_less(0.5)
	assert_vector(kick.transform.origin).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.01)


func _shooter() -> Node3D:
	var shooter: Node3D = auto_free(Node3D.new())
	add_child(shooter)
	shooter.global_position = TARGET
	return shooter


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
