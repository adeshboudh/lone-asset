extends GdUnitTestSuite
## A killed soldier falls as a physical body: down, the way the bullet pushes, and then lies still.

const SOLDIER: PackedScene = preload("res://game/ai/guard/soldier/guard_soldier.tscn")

var _floor: StaticBody3D
var _guard: Guard
var _body: SoldierBody


func before_test() -> void:
	_floor = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	shape.shape = box
	shape.position.y = -0.5
	_floor.add_child(shape)
	add_child(_floor)
	_guard = SOLDIER.instantiate()
	_guard.profile = load("res://data/ai/guard_default.tres")
	add_child(_guard)
	_guard.set_physics_process(false)
	_body = _guard.get_node("Soldier")
	await _ticks(3)


func after_test() -> void:
	_guard.free()
	_floor.free()


func test_a_shot_from_the_front_throws_the_body_back_and_it_comes_to_rest() -> void:
	# The guard faces -Z, so the bullet flies towards +Z.
	_kill(&"torso", 1.3, Vector3.BACK)
	await _ticks(300)
	assert_float(_bone(SoldierMotion.CHEST).z).is_greater(0.3)
	_assert_lies_still()


func test_a_shot_from_behind_throws_it_forward() -> void:
	_kill(&"torso", 1.3, Vector3.FORWARD)
	await _ticks(300)
	assert_float(_bone(SoldierMotion.CHEST).z).is_less(-0.3)
	_assert_lies_still()


func test_a_head_shot_drops_the_body_without_throwing_it_far() -> void:
	_kill(&"head", 1.65, Vector3.BACK)
	await _ticks(300)
	# Falling over backward moves the hips about a leg's length.
	assert_float(Vector3(_bone(&"Bone.001").x, 0.0, _bone(&"Bone.001").z).length()).is_less(1.7)
	_assert_lies_still()


func test_a_death_without_a_shooter_works() -> void:
	_kill(&"", 1.0, Vector3.ZERO)
	await _ticks(300)
	_assert_lies_still()


func test_every_part_stays_attached_while_falling() -> void:
	_kill(&"limb", 0.5, Vector3.BACK)
	for i: int in 90:
		await get_tree().physics_frame
		await get_tree().process_frame
		assert_float(_bone(&"Bone.007").distance_to(_bone(&"Bone.008"))).is_less(0.6)
		assert_float(_bone(&"Bone.013").distance_to(_bone(&"Bone.014"))).is_less(0.45)
		assert_float(_bone(SoldierMotion.CHEST).distance_to(_bone(SoldierMotion.HEAD))).is_less(0.45)


func test_a_head_shot_from_the_front_bends_no_joint_past_what_a_human_can() -> void:
	_kill(&"head", 1.65, Vector3.BACK)
	await _assert_human_all_the_way_down()


func test_a_shot_in_the_back_bends_no_joint_past_what_a_human_can() -> void:
	_kill(&"torso", 1.3, Vector3.FORWARD)
	await _assert_human_all_the_way_down()


## Joints give a little when the body hits the ground, hence the margin.
func _assert_human_all_the_way_down() -> void:
	var margin: Vector3 = Vector3(25.0, 30.0, 40.0)
	for i: int in 180:
		await get_tree().physics_frame
		await get_tree().process_frame
		var spine: Vector3 = _bend(&"Bone", SoldierMotion.CHEST, Vector3.UP)
		var neck: Vector3 = _bend(SoldierMotion.CHEST, SoldierMotion.HEAD, Vector3.UP)
		assert_vector(spine).is_between(SoldierRagdoll.HUMAN[1][0] - margin, SoldierRagdoll.HUMAN[1][1] + margin)
		assert_vector(neck).is_between(SoldierRagdoll.HUMAN[2][0] - margin, SoldierRagdoll.HUMAN[2][1] + margin)
		# Knees never bend forward.
		assert_float(_bend(&"Bone.007", &"Bone.008", Vector3.DOWN).x).is_less(15.0)
		assert_float(_bend(&"Bone.010", &"Bone.011", Vector3.DOWN).x).is_less(15.0)


func _bend(from: StringName, to: StringName, rest: Vector3) -> Vector3:
	return RagdollRules.bend(_turn(from).inverse() * _turn(to), rest)


func _turn(bone: StringName) -> Basis:
	var skeleton: Skeleton3D = _body.motion.get_skeleton()
	var index: int = skeleton.find_bone(bone)
	return skeleton.get_bone_global_pose(index).basis * skeleton.get_bone_global_rest(index).basis.inverse()


func _assert_lies_still() -> void:
	assert_bool(_body.ragdoll.at_rest).is_true()
	assert_float(_bone(SoldierMotion.CHEST).y).is_between(0.0, 0.7)
	assert_float(_bone(SoldierMotion.HEAD).y).is_between(0.0, 0.9)
	# Only the rifle is left of the physics parts.
	assert_int(_body.ragdoll.find_children("*", "RigidBody3D", true, false).size()).is_equal(1)


func _kill(zone: StringName, height: float, direction: Vector3) -> void:
	seed(7)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 1000.0
	info.hit_zone = zone
	info.hit_position = _guard.global_position + Vector3.UP * height
	info.direction = direction
	_guard.health.apply_damage(info)


func _bone(bone: StringName) -> Vector3:
	var skeleton: Skeleton3D = _body.motion.get_skeleton()
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
