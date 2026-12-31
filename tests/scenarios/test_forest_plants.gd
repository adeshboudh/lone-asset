extends GdUnitTestSuite
## Plants of the forest that react: thin trees break and fall, are saved, and ferns and small firs rustle.

const COURSE: PackedScene = preload("res://arena/movement_course.tscn")

var _course: Node3D
var _gate: ForestGate
var _controller: Controller
var _trees: ThinTrees
var _noises: Array[NoiseEvent] = []


func before_test() -> void:
	await _load_forest()
	_noises.clear()
	EventBus.noise_emitted.connect(_remember)


func after_test() -> void:
	EventBus.noise_emitted.disconnect(_remember)
	_course.free()
	Platform.release_mouse()


func test_bullets_break_a_thin_tree_and_it_falls_away_from_the_shooter() -> void:
	var tree: int = _tree_in_the_open()
	var foot: Vector3 = _trees.tree_transform(tree).origin
	var drawn: int = _drawn()
	var way: Vector3 = _clear_way(foot)
	_shoot(foot, way, 5.0)
	assert_bool(_trees.is_broken(tree)).is_false()
	assert_int(_drawn()).is_equal(drawn)
	_shoot(foot, way, 1000.0)
	assert_bool(_trees.is_broken(tree)).is_true()
	assert_int(_drawn()).is_equal(drawn - 1)
	assert_int(_trees.falling_count).is_equal(1)
	await _until_all_lie()
	var entry: Dictionary = _trees.save_state()[0]
	var turn: Array = entry["turn"]
	var top: Vector3 = Basis(Quaternion(turn[0], turn[1], turn[2], turn[3])).y
	assert_float(rad_to_deg(top.angle_to(Vector3.UP))).is_greater(45.0)
	assert_float(Vector3(top.x, 0.0, top.z).normalized().dot(way)).is_greater(0.6)
	# It neither rolled nor slid away.
	var broke_at: Vector3 = foot + Vector3.UP * _trees.break_height
	assert_float(SaveRules.array_to_vector(entry["lies_at"]).distance_to(broke_at)).is_less(1.5)
	# It lies on the ground, neither in it nor above it.
	var middle: Vector3 = SaveRules.array_to_vector(entry["lies_at"]) + top * 1.8
	var ground: float = _trees.terrain.data.get_height(middle)
	assert_float(middle.y - ground).is_between(-0.2, 1.6)
	var falls: Array = _noises.filter(func(noise: NoiseEvent) -> bool: return noise.type == NoiseEvent.TREE_FALL)
	assert_int(falls.size()).is_equal(1)
	# Nothing solid is left.
	assert_dict(_ray(foot + Vector3.UP * 1.2 - way * 0.6, foot + Vector3.UP * 1.2 + way * 0.6, 1)).is_empty()


func test_only_a_few_trees_fall_at_once_and_the_others_follow() -> void:
	for tree: int in 7:
		_trees.break_tree(tree, Vector3.RIGHT)
	assert_int(_trees.falling_count).is_equal(ThinTrees.SETTINGS.max_falling)
	await _until_all_lie()
	var saved: Array = _trees.save_state()
	assert_int(saved.size()).is_equal(7)
	for entry: Dictionary in saved:
		assert_bool(entry.has("turn")).is_true()


func test_broken_trees_stay_broken_after_loading_a_checkpoint() -> void:
	var drawn: int = _drawn()
	_trees.break_tree(4, Vector3.BACK)
	await _until_all_lie()
	_trees.break_tree(9, Vector3.RIGHT)
	var world: Dictionary = SaveRules.from_text(SaveRules.to_text({"trees": _gate.save_state()}))
	_course.free()
	await _load_forest(world["trees"])
	assert_bool(_trees.is_broken(4)).is_true()
	assert_int(_trees.save_state()[0]["lies_at"].size()).is_equal(3)
	# The one that was still falling falls again.
	assert_bool(_trees.is_broken(9)).is_true()
	assert_int(_trees.falling_count).is_equal(1)
	assert_int(_drawn()).is_equal(drawn - 2)


## Before the forest door is opened, a second checkpoint keeps what the first one knew.
func test_a_checkpoint_without_the_forest_keeps_the_broken_trees() -> void:
	_course.free()
	_course = COURSE.instantiate()
	add_child(_course)
	_gate = _course.get_node("ForestGate")
	var saved: Array = [{"at": [1.0, 2.0, 3.0], "push": [1.0, 0.0, 0.0]}]
	_gate.load_state(saved)
	assert_array(_gate.save_state()).is_equal(saved)


func test_the_player_rustles_through_ferns_louder_when_running() -> void:
	var plants: Undergrowth = _gate.forest.get_node("Undergrowth")
	assert_int(plants.plants.size()).is_greater(5000)
	var plant: Vector4 = plants.plants[0]
	var beside: Vector3 = Vector3(plant.x, plant.y, plant.z)
	_controller.process_mode = Node.PROCESS_MODE_DISABLED
	_controller.global_position = beside + Vector3.RIGHT * 6.0
	await _ticks(2)
	_noises.clear()
	for i: int in 60:
		_controller.global_position = beside + Vector3.RIGHT * (1.5 - i * 0.05)
		await _ticks(1)
	var rustles: Array = _noises.filter(func(noise: NoiseEvent) -> bool: return noise.type == NoiseEvent.RUSTLE)
	assert_array(rustles).is_not_empty()
	assert_float(rustles[0].radius_m).is_equal(NoiseSystem.profiles.rustle_walk_m)
	# Standing still in the plants is silent.
	_controller.global_position = beside
	await _ticks(40)
	_noises.clear()
	await _ticks(40)
	assert_array(_noises).is_empty()
	var profiles: NoiseProfiles = NoiseSystem.profiles
	assert_float(profiles.rustle_radius(NoiseEvent.FOOTSTEP_CROUCH)).is_less(profiles.rustle_walk_m)
	assert_float(profiles.rustle_radius(NoiseEvent.FOOTSTEP_SPRINT)).is_greater(profiles.rustle_walk_m)
	# The shaders know where the player is.
	var places: PackedVector4Array = plants.materials[0].get_shader_parameter(&"walkers")
	assert_float(Vector2(places[0].x - beside.x, places[0].z - beside.z).length()).is_less(0.1)


## Eyes are stopped by a crown, bullets and people are not.
func test_a_crown_hides_but_does_not_protect() -> void:
	var tree: int = _tree_in_the_open()
	var foot: Vector3 = _trees.tree_transform(tree).origin
	# Beside the trunk, through the needles.
	var way: Vector3 = _clear_way(foot)
	var side: Vector3 = way.cross(Vector3.UP) * 0.3
	var from: Vector3 = foot + Vector3.UP * 1.3 + side - way * 1.4
	var to: Vector3 = foot + Vector3.UP * 1.3 + side + way * 1.4
	assert_dict(_ray(from, to, PerceptionRules.LOS_MASK)).is_not_empty()
	assert_dict(_ray(from, to, 1 | 4)).is_empty()
	assert_int(_controller.collision_mask & PerceptionRules.FOLIAGE_LAYER).is_equal(0)
	_trees.break_tree(tree, way)
	await _ticks(2)
	assert_object(_ray(from, to, PerceptionRules.LOS_MASK).get("collider")).is_not_same(_trees.crowns)


# --- Helpers ------------------------------------------------------------------------------------------

func _load_forest(broken: Array = []) -> void:
	_course = COURSE.instantiate()
	add_child(_course)
	_course.get_node("Guards").process_mode = Node.PROCESS_MODE_DISABLED
	_gate = _course.get_node("ForestGate")
	_controller = (_course.get_node("Core") as PlayerCore).controller
	_gate.load_state(broken)
	(_gate.get_node("Door") as Door).open(_controller)
	await _ticks(3)
	_trees = _gate.forest.get_node("ThinTrees")


## A thin tree with nothing solid close to it.
func _tree_in_the_open() -> int:
	for tree: int in _trees.tree_count():
		if _clear_way(_trees.tree_transform(tree).origin) != Vector3.ZERO:
			return tree
	return -1


## A level direction along which nothing solid but the tree itself stands within 5 m, on nearly even ground.
func _clear_way(foot: Vector3) -> Vector3:
	for i: int in 12:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0)
		var up: Vector3 = Vector3.UP * 1.3
		var clear: bool = _ray(foot + up + way * 0.3, foot + up + way * 5.0, 1).is_empty() \
			and _ray(foot + up - way * 0.3, foot + up - way * 5.0, 1).is_empty()
		for side: float in [-0.3, 0.3]:
			var beside: Vector3 = way.cross(Vector3.UP) * side + up
			clear = clear and _ray(foot + beside - way * 1.4, foot + beside + way * 1.4, 1).is_empty()
		if clear:
			return way
	return Vector3.ZERO


func _shoot(foot: Vector3, way: Vector3, damage: float) -> void:
	Bullets.fire(foot + Vector3.UP * 1.3 - way * 3.0, way, Bullets.SETTINGS.caliber(".223"), 0.0, damage, 100.0, 1 | 4, null)


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	return _course.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


## Thin trees that Terrain3D draws.
func _drawn() -> int:
	var count: int = 0
	for region: Terrain3DRegion in _trees.terrain.data.get_regions_active(false, false):
		for cell: Array in (region.instances.get(_trees.mesh_id, {}) as Dictionary).values():
			count += (cell[0] as Array).size()
	return count


func _until_all_lie() -> void:
	for i: int in 30 * Engine.physics_ticks_per_second:
		await _ticks(1)
		if _trees.falling_count == 0:
			return


func _remember(noise: NoiseEvent) -> void:
	_noises.append(noise)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
