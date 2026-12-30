extends GdUnitTestSuite
## A bullet that visibly meets a soldier's head hits the head, helmet included, in every motion.

const SOLDIER: PackedScene = preload("res://game/ai/guard/soldier/guard_soldier.tscn")
const CALIBER: String = "5.45x39"
const MASK: int = 5  # world and hit_shapes

var _guard: Guard
var _body: SoldierBody
var _hits: Array[DamageInfo] = []


func before_test() -> void:
	_hits.clear()
	_guard = SOLDIER.instantiate()
	_guard.profile = load("res://data/ai/guard_default.tres")
	add_child(_guard)
	_guard.set_physics_process(false)
	_guard.health.max_health = 100000.0
	_guard.health.reset()
	_guard.health.damaged.connect(func(info: DamageInfo, _amount: float) -> void: _hits.append(info))
	_body = _guard.get_node("Soldier")
	_body.set_process(false)


func after_test() -> void:
	Bullets.clear()
	_guard.free()


## Shots at the edges of the helmet, from the front and from the side.
@warning_ignore("unused_parameter")
func test_the_whole_helmet_counts_as_head(clip: StringName, test_parameters := [
		[&"idle"], [&"walk"], [&"ready_walk"], [&"aim_walk"], [&"run"], [&"reload"]]) -> void:
	_body.motion.searching = clip == &"ready_walk"
	for moment: float in [0.1, 0.35, 0.6, 0.85]:
		await _pose(clip, moment)
		for from: Vector3 in [Vector3.FORWARD, Vector3.RIGHT]:
			for point: Vector3 in _helmet_edges(from):
				await _pose(clip, moment)  # the hit before made the soldier flinch
				_hits.clear()
				_shoot(point + from * 8.0, -from)
				assert_int(_hits.size()).is_equal(1)
				if not _hits.is_empty():
					assert_str(_hits[0].hit_zone).is_equal("head")


func test_the_chest_and_a_leg_are_what_they_look_like() -> void:
	await _pose(&"run", 0.3)
	for entry: Array in [[SoldierMotion.CHEST, "torso"], [&"Bone.008", "limb"], [&"Bone.011", "limb"]]:
		await _pose(&"run", 0.3)
		_hits.clear()
		_shoot(_bone(entry[0]) + Vector3.BACK * 8.0, Vector3.FORWARD)
		assert_int(_hits.size()).is_equal(1)
		assert_str(_hits[0].hit_zone).is_equal(entry[1])


func test_a_shot_beside_the_neck_goes_past() -> void:
	await _pose(&"idle", 0.2)
	_shoot(_bone(SoldierMotion.HEAD) + Vector3(0.3, 0.05, -8.0), Vector3.BACK)
	assert_int(_hits.size()).is_equal(0)


## The player shoots at the picture; a guard must not run out from under it within the same tick.
func test_the_shapes_stay_where_the_soldier_was_drawn() -> void:
	await _pose(&"run", 0.3)
	var head: Vector3 = _bone(SoldierMotion.HEAD) + Vector3.UP * 0.12
	_guard.global_position += Vector3(5.2 / 60.0 * 2.0, 0.0, 0.0)
	_shoot(head + Vector3.FORWARD * 8.0, Vector3.BACK)
	assert_int(_hits.size()).is_equal(1)
	assert_str(_hits[0].hit_zone).is_equal("head")


func test_a_guard_does_not_shoot_himself() -> void:
	await _pose(&"aim", 0.2)
	for i: int in 20:
		_guard.weapon.update(1.0, true, _guard.global_position + Vector3(0.0, 1.4, -30.0), 0.0)
	assert_int(_guard.weapon.shots_fired).is_greater(10)
	assert_int(_hits.size()).is_equal(0)


func test_bullets_pass_over_the_dead() -> void:
	await _pose(&"idle", 0.2)
	var head: Vector3 = _bone(SoldierMotion.HEAD)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 1000000.0
	_guard.health.apply_damage(info)
	await _ticks(2)
	assert_int(_guard.find_children("*", "HitPart", true, false).size()).is_equal(0)
	_hits.clear()
	_shoot(head + Vector3.FORWARD * 8.0, Vector3.BACK)
	assert_int(_hits.size()).is_equal(0)


## The helmet's outermost points as seen from `from`, 1.5 cm inside its outline, and its middle.
func _helmet_edges(from: Vector3) -> Array[Vector3]:
	var helmet: MeshInstance3D = _guard.find_children("pol helmet", "MeshInstance3D", true, false)[0]
	var vertices: PackedVector3Array = helmet.global_transform * (helmet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var middle: Vector3 = Vector3.ZERO
	for vertex: Vector3 in vertices:
		middle += vertex / vertices.size()
	var points: Array[Vector3] = [middle]
	var side: Vector3 = Vector3.UP.cross(from)
	for way: Vector3 in [Vector3.UP, side, -side]:
		var best: Vector3 = vertices[0]
		for vertex: Vector3 in vertices:
			if vertex.dot(way) > best.dot(way):
				best = vertex
		points.append(best + (middle - best).slide(from).normalized() * 0.015)
	return points


func _shoot(from: Vector3, direction: Vector3) -> void:
	Bullets.fire(from, direction, Bullets.SETTINGS.caliber(CALIBER), 8.0, 1.0, 0.0, MASK, null)


func _bone(bone: StringName) -> Vector3:
	for part: HitPart in _guard.find_children("*", "HitPart", true, false):
		if part.bone == bone:
			return part.global_position
	return Vector3.INF


func _pose(clip: StringName, moment: float) -> void:
	var player: AnimationPlayer = _body.find_children("*", "AnimationPlayer", true, false)[0]
	player.play(clip, 0.0)
	player.seek(player.get_animation(clip).length * moment, true)
	player.speed_scale = 0.0
	_body.motion._jolt = Vector3.ZERO
	_body.motion._jolt_speed = Vector3.ZERO
	await _ticks(1)
	await get_tree().process_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
		await get_tree().process_frame
