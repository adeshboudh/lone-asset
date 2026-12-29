extends GdUnitTestSuite
## Bullets land where the sight points, with every kind of sight and from the hip, up to the calibre's sight distance.

var _game_data: GameData = load("res://resources/GameData.tres")

var _core: PlayerCore
var _loadout: Loadout
var _wall: Wall


class Wall:
	extends StaticBody3D
	var hit: Vector3 = Vector3.INF

	func take_hit(_damage: float, point: Vector3, _distance: float, _shooter: Node = null, _direction: Vector3 = Vector3.ZERO) -> void:
		hit = point


func before_test() -> void:
	Bullets.clear()
	var ground: StaticBody3D = auto_free(StaticBody3D.new())
	_shape(ground, Vector3(60.0, 1.0, 60.0))
	ground.position.y = -0.5
	add_child(ground)
	_wall = auto_free(Wall.new())
	_shape(_wall, Vector3(60.0, 60.0, 1.0))
	_wall.position.z = 5000.0
	add_child(_wall)
	_core = auto_free((load("res://scenes/core.tscn") as PackedScene).instantiate())
	add_child(_core)
	_core.controller.requireCapture = false
	_loadout = auto_free(Loadout.new())
	_loadout.player = _core
	add_child(_loadout)
	_game_data.freeze = false


func after_test() -> void:
	for action: StringName in [&"aim", &"forward"]:
		Input.action_release(action)
	Bullets.clear()


func test_every_kind_of_sight_is_exact_up_to_its_distance() -> void:
	for setup: Array in [["ak12", ""], ["ak12", "ACOG"], ["ak12", "EXPS"], ["ak12", "Vudu"], ["svd", "POSP"], ["mosin", "PU"],
			["glock17", "RMR"]]:
		_loadout.equip(setup[0], setup[1])
		Input.action_press(&"aim")
		await _ticks(70)
		for distance: float in [5.0, 25.0, _sight_distance()]:
			assert_float(await _error(distance)).override_failure_message("%s at %d m" % [setup, distance]).is_less(0.015)
		Input.action_release(&"aim")


func test_hip_shots_follow_the_view_and_not_the_offset_gun() -> void:
	await _ticks(70)
	assert_float(_core.get_camera().to_local(_loadout.current_rig.raycast.global_position).x).is_greater(0.05)
	for distance: float in [5.0, 10.0, 50.0]:
		assert_float(await _error(distance)).is_less(0.015)


## The start of the training course: a wire fence a few metres ahead must not bend the shots that go through it.
func test_a_fence_in_between_changes_nothing() -> void:
	var fence: Node3D = auto_free((load("res://content/environment/props/fence/sm_wall_fence_straight.tscn") as PackedScene).instantiate())
	fence.position.z = _core.get_camera().global_position.z - 5.0
	add_child(fence)
	await _ticks(70)
	assert_float(await _error(40.0)).is_less(0.02)


func test_far_shots_drop_below_the_sight() -> void:
	Input.action_press(&"aim")
	await _ticks(70)
	assert_float(await _error(300.0)).is_between(0.1, 0.6)


func test_with_the_laser_on_hip_shots_land_on_its_point() -> void:
	_loadout.equip("ak12", "", "", "ANPEQ")
	await _ticks(70)
	var rig: WeaponRig = _loadout.current_rig
	rig.attachments.get_node("ANPEQ").set("active", true)
	assert_vector(rig.SightOrigin()).is_equal_approx(rig.raycast.global_position, Vector3.ONE * 0.001)
	_game_data.isAiming = true
	assert_vector(rig.SightOrigin()).is_equal_approx(_core.get_camera().global_position, Vector3.ONE * 0.001)
	_game_data.isAiming = false


func test_walking_does_not_tip_the_gun() -> void:
	Input.action_press(&"forward")
	await _ticks(60)
	assert_float((_loadout.current_rig.get_node("Handling/Sway/Noise/Tilt") as Node3D).rotation.x).is_equal_approx(0.0, 0.0001)


func _sight_distance() -> float:
	return Bullets.SETTINGS.caliber((_loadout.current_rig.data as WeaponData).caliber).zero_m


## Metres between the point under the sight and the hole, on a wall this far away.
func _error(distance: float) -> float:
	var camera: Camera3D = _core.get_camera()
	var ahead: Vector3 = -camera.global_basis.z
	_wall.global_transform = Transform3D(camera.global_basis, camera.global_position + ahead * (distance + 0.5))
	_wall.hit = Vector3.INF
	await _ticks(2)
	var aim: Vector3 = _loadout.current_rig.raycast.global_basis.z.normalized()
	var wanted: Vector3 = camera.global_position + aim * (distance / aim.dot(ahead))
	_loadout.current_rig.Raycast(0.0)
	for i: int in 60:
		if _wall.hit != Vector3.INF:
			break
		await _ticks(1)
	return _wall.hit.distance_to(wanted)


func _shape(body: StaticBody3D, size: Vector3) -> void:
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
