extends GdUnitTestSuite
## Bullets in a bare world: time to arrive, drop, bouncing, going through things, and what a hit leaves behind.

const LEVEL_ROUND: float = 0.0  # no sight setting: fired exactly along the aim

var _world: Node3D
var _effects: ImpactEffects
var _round: CaliberDefinition
var _sounds: Array[StringName] = []


class Plate:
	extends StaticBody3D
	var hits: Array[Dictionary] = []

	func take_hit(damage: float, point: Vector3, distance: float, _shooter: Node = null, direction: Vector3 = Vector3.ZERO) -> void:
		hits.append({"damage": damage, "point": point, "distance": distance, "direction": direction})


func before_test() -> void:
	_sounds.clear()
	Bullets.clear()
	_world = auto_free(Node3D.new())
	add_child(_world)
	_effects = ImpactEffects.new()
	_world.add_child(_effects)
	_round = CaliberDefinition.new()
	_round.muzzle_velocity = 600.0
	Audio.sound_played.connect(_on_sound)
	await _ticks(2)


func after_test() -> void:
	Audio.sound_played.disconnect(_on_sound)
	Bullets.clear()


func test_a_far_shot_takes_time_and_drops() -> void:
	var plate: Plate = _plate(Vector3(0.0, 0.0, -150.0))
	await _ticks(2)
	_fire(Vector3.ZERO, Vector3.FORWARD)
	assert_int(plate.hits.size()).is_equal(0)
	assert_int(Bullets.active_count).is_equal(1)
	await _ticks(8)
	assert_int(plate.hits.size()).is_equal(0)
	await _ticks(14)
	assert_int(plate.hits.size()).is_equal(1)
	assert_float((plate.hits[0]["point"] as Vector3).y).is_equal_approx(-BulletRules.drop(150.0, 600.0, 9.81, _round.drag_per_m), 0.05)
	assert_float(plate.hits[0]["distance"]).is_equal_approx(150.0, 0.3)
	assert_int(Bullets.active_count).is_equal(0)


func test_a_near_shot_lands_at_once() -> void:
	var plate: Plate = _plate(Vector3(0.0, 0.0, -6.0))
	await _ticks(2)
	_fire(Vector3.ZERO, Vector3.FORWARD)
	assert_int(plate.hits.size()).is_equal(1)


func test_a_shallow_shot_bounces_off_metal_and_still_hurts_less() -> void:
	_box(&"metal", Vector3(0.0, -0.5, -5.0), Vector3(4.0, 1.0, 10.0))
	var plate: Plate = _plate(Vector3(0.0, 1.0, -20.0))
	await _ticks(2)
	_fire(Vector3(0.0, 0.5, 0.0), Vector3(0.0, -0.5, -5.0))
	await _ticks(6)
	assert_int(plate.hits.size()).is_equal(1)
	assert_float(plate.hits[0]["damage"]).is_between(1.0, 99.0)
	assert_float((plate.hits[0]["direction"] as Vector3).y).is_greater(0.0)


func test_a_steep_shot_does_not_bounce() -> void:
	_box(&"concrete", Vector3(0.0, -0.5, -5.0), Vector3(20.0, 1.0, 20.0))
	await _ticks(2)
	_fire(Vector3(0.0, 2.0, 0.0), Vector3(0.0, -1.0, -1.0))
	assert_int(Bullets.active_count).is_equal(0)
	assert_int(_effects.mark_count()).is_equal(1)


func test_a_plank_lets_a_rifle_through_even_with_the_target_right_behind_it() -> void:
	_box(&"wood", Vector3(0.0, 0.0, -4.0), Vector3(2.0, 2.0, 0.05))
	var plate: Plate = _plate(Vector3(0.0, 0.0, -4.15))
	await _ticks(2)
	_fire(Vector3.ZERO, Vector3.FORWARD)
	assert_int(plate.hits.size()).is_equal(1)
	assert_float(plate.hits[0]["damage"]).is_between(50.0, 99.0)
	# In and out.
	assert_int(_effects.mark_count()).is_greater_equal(2)


func test_thick_wood_concrete_and_a_weak_round_stop() -> void:
	var plate: Plate = _plate(Vector3(0.0, 0.0, -8.0))
	var wood: StaticBody3D = _box(&"wood", Vector3(0.0, 0.0, -4.0), Vector3(2.0, 2.0, 0.6))
	await _ticks(2)
	_fire(Vector3.ZERO, Vector3.FORWARD)
	wood.free()
	var wall: StaticBody3D = _box(&"concrete", Vector3(0.0, 0.0, -4.0), Vector3(2.0, 2.0, 0.05))
	await _ticks(2)
	_fire(Vector3.ZERO, Vector3.FORWARD)
	wall.free()
	_box(&"wood", Vector3(0.0, 0.0, -4.0), Vector3(2.0, 2.0, 0.1))
	await _ticks(2)
	_fire(Vector3.ZERO, Vector3.FORWARD, 15.0)
	await _ticks(3)
	assert_int(plate.hits.size()).is_equal(0)


## The training course is built from CSG boxes joined into one body, whose collision is a surface and not a solid.
func test_joined_level_geometry_works_the_same() -> void:
	var level: CSGCombiner3D = CSGCombiner3D.new()
	level.use_collision = true
	level.set_meta(&"surface", &"wood")
	for z: float in [-4.0, -4.6]:
		var board: CSGBox3D = CSGBox3D.new()
		board.size = Vector3(2.0, 2.0, 0.05)
		board.position.z = z
		level.add_child(board)
	_world.add_child(level)
	var plate: Plate = _plate(Vector3(0.0, 0.0, -6.0))
	await _ticks(4)
	_fire(Vector3.ZERO, Vector3.FORWARD)
	assert_int(plate.hits.size()).is_equal(1)
	# In and out of both boards, and the plate.
	assert_int(_effects.mark_count()).is_equal(5)


func test_each_material_has_its_own_sound() -> void:
	for surface: StringName in [&"wood", &"metal", &"concrete"]:
		var box: StaticBody3D = _box(surface, Vector3(0.0, 0.0, -4.0), Vector3(2.0, 2.0, 0.5))
		await _ticks(2)
		_fire(Vector3.ZERO, Vector3.FORWARD)
		assert_bool(_sounds.has(StringName("impact_" + surface))).override_failure_message(surface).is_true()
		box.free()


func test_chips_fall_and_come_to_rest_on_the_floor() -> void:
	_box(&"concrete", Vector3(0.0, -0.5, 0.0), Vector3(20.0, 1.0, 20.0))
	_box(&"concrete", Vector3(0.0, 1.5, -4.0), Vector3(4.0, 3.0, 0.3))
	await _ticks(2)
	_fire(Vector3(0.0, 1.5, 0.0), Vector3.FORWARD)
	var chips: Array[RigidBody3D] = (_effects.find_children("*", "ImpactShards", true, false)[0] as ImpactShards).flying()
	assert_int(chips.size()).is_equal(3)
	await _ticks(120)
	for chip: RigidBody3D in chips:
		assert_float(chip.global_position.y).is_between(0.0, 0.05)
		assert_float(chip.linear_velocity.length()).is_less(0.3)


## The forest's rocks are made like this.
func test_a_body_without_a_node_is_hit_like_stone() -> void:
	var shape: RID = PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(shape, Vector3.ONE)
	var body: RID = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(body, shape)
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -5.0)))
	PhysicsServer3D.body_set_space(body, _world.get_world_3d().space)
	await _ticks(2)
	_fire(Vector3.ZERO, Vector3.FORWARD)
	PhysicsServer3D.free_rid(body)
	PhysicsServer3D.free_rid(shape)
	assert_int(_effects.mark_count()).is_equal(1)
	assert_bool(_sounds.has(&"impact_concrete")).is_true()


func test_fence_wire_lets_bullets_through_and_its_base_does_not() -> void:
	var fence: Node3D = (load("res://content/environment/props/fence/sm_wall_fence_straight.tscn") as PackedScene).instantiate()
	fence.position = Vector3(0.0, 0.0, -4.0)
	_world.add_child(fence)
	var plate: Plate = _plate(Vector3(0.0, 0.0, -6.0))
	await _ticks(2)
	_fire(Vector3(0.0, 0.4, 0.0), Vector3.FORWARD, 15.0)
	assert_int(plate.hits.size()).is_equal(0)
	_fire(Vector3(0.0, 1.5, 0.0), Vector3.FORWARD, 15.0)
	assert_int(plate.hits.size()).is_equal(1)
	assert_float(plate.hits[0]["damage"]).is_greater(90.0)


func test_a_bullet_past_the_head_is_heard_once() -> void:
	var camera: Camera3D = Camera3D.new()
	_world.add_child(camera)
	camera.make_current()
	camera.position = Vector3(1.0, 0.0, -30.0)
	await _ticks(2)
	_fire(Vector3.ZERO, Vector3.FORWARD)
	await _ticks(12)
	assert_int(_sounds.count(&"bullet_crack")).is_equal(1)


func _fire(from: Vector3, aim: Vector3, power: float = 60.0) -> void:
	Bullets.fire(from, aim, _round, LEVEL_ROUND, 100.0, power, 3, null)


func _box(surface: StringName, at: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"surface", surface)
	_shape(body, at, size)
	return body


func _plate(at: Vector3) -> Plate:
	var plate: Plate = Plate.new()
	_shape(plate, at, Vector3(8.0, 8.0, 0.1))
	return plate


func _shape(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	body.position = at
	_world.add_child(body)


func _on_sound(id: StringName, _bus: StringName) -> void:
	_sounds.append(id)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
