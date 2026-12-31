extends GdUnitTestSuite
## The door from the training course to the forest test area: loads it once, holds the player up, hides it again.

const COURSE: PackedScene = preload("res://arena/movement_course.tscn")

var _course: Node3D
var _gate: ForestGate
var _controller: Controller


func before_test() -> void:
	_course = COURSE.instantiate()
	add_child(_course)
	_course.get_node("Guards").process_mode = Node.PROCESS_MODE_DISABLED
	_gate = _course.get_node("ForestGate")
	_controller = (_course.get_node("Core") as PlayerCore).controller
	await _ticks(5)


func after_test() -> void:
	_course.free()
	Platform.release_mouse()


func test_the_forest_loads_when_the_door_opens_and_hides_when_it_shuts() -> void:
	assert_object(_gate.forest).is_null()
	var door: Door = _gate.get_node("Door")
	door.open(_controller)
	await _ticks(3)
	var forest: Node3D = _gate.forest
	assert_object(forest).is_not_null()
	assert_bool(forest.is_visible_in_tree()).is_true()
	door.close(_controller)
	await _ticks(int(door.swing_time_s * Engine.physics_ticks_per_second) + 10)
	assert_bool(forest.visible).is_false()
	door.open(_controller)
	await _ticks(3)
	assert_object(_gate.forest).is_same(forest)
	assert_bool(forest.visible).is_true()


## As when a checkpoint made in the forest is loaded: the door is shut and the player stands outside.
func test_the_ground_holds_the_player_outside() -> void:
	# On the path, where no rocks are placed.
	_controller.global_position = Vector3(-60.0, 40.0, 35.7)
	await _ticks(3)
	var terrain: Terrain3D = _gate.forest.get_node("Terrain")
	var height: float = terrain.data.get_height(Vector3(-60.0, 0.0, 35.7))
	assert_bool(is_nan(height)).is_false()
	_controller.global_position = Vector3(-60.0, height + 0.3, 35.7)
	_controller.velocity = Vector3.ZERO
	await _ticks(Engine.physics_ticks_per_second)
	assert_float(_controller.global_position.y).is_equal_approx(height, 0.25)
	assert_bool(_gate.forest.visible).is_true()
	# Far from the player the ground is solid too.
	var far: Vector3 = Vector3(-200.0, 0.0, -60.0)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(far + Vector3.UP * 100.0, far + Vector3.DOWN * 50.0)
	assert_dict(_course.get_world_3d().direct_space_state.intersect_ray(ray)).is_not_empty()


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func test_low_graphics_change_to_simple_trees_sooner() -> void:
	var before: int = Settings.quality
	(_gate.get_node("Door") as Door).open(_controller)
	Settings.quality = SettingsRules.Quality.MEDIUM
	await _ticks(3)
	var fir: Terrain3DMeshAsset = (_gate.forest.get_node("Terrain") as Terrain3D).assets.get_mesh_asset(ForestRules.Kind.GIANT)
	var near: float = fir.lod0_range
	var far: float = fir.lod2_range
	Settings.quality = SettingsRules.Quality.LOW
	await _ticks(3)
	assert_float(fir.lod0_range).is_equal_approx(near * SettingsRules.preset(SettingsRules.Quality.LOW)["tree_detail"], 0.01)
	assert_float(fir.lod2_range).is_equal(far)
	Settings.quality = SettingsRules.Quality.MEDIUM
	await _ticks(3)
	assert_float(fir.lod0_range).is_equal_approx(near, 0.01)
	Settings.quality = before


## Guards walk on the post's navigation mesh; a trunk or stone on it would stop them.
func test_nothing_solid_stands_where_guards_walk() -> void:
	(_gate.get_node("Door") as Door).open(_controller)
	await _ticks(3)
	var regions: Array[Node] = _gate.forest.find_children("*", "NavigationRegion3D", true, false)
	assert_array(regions).is_not_empty()
	await _ticks(5)
	var map: RID = (regions[0] as NavigationRegion3D).get_navigation_map()
	var post: Vector3 = (regions[0] as NavigationRegion3D).get_bounds().get_center()
	assert_float(NavigationServer3D.map_get_closest_point(map, post).distance_to(post)).is_less(5.0)
	var things: Array[Node] = []
	for body: String in ["Trunks", "ThinTrees", "Stones", "DeadWood"]:
		things.append_array(_gate.forest.get_node(body).get_children())
		assert_int(_gate.forest.get_node(body).get_child_count()).is_greater(100)
	var blocking: Array[Vector3] = []
	for thing: CollisionShape3D in things:
		var foot: Vector3 = thing.global_position
		var walkable: Vector3 = NavigationServer3D.map_get_closest_point(map, foot)
		if Vector2(foot.x - walkable.x, foot.z - walkable.z).length() < 0.3 and absf(foot.y - walkable.y) < 5.0:
			blocking.append(foot)
	assert_array(blocking).is_empty()


func test_a_boulder_stops_bullets_and_the_player() -> void:
	(_gate.get_node("Door") as Door).open(_controller)
	await _ticks(3)
	var stones: StaticBody3D = _gate.forest.get_node("Stones")
	var middle: Vector3 = (stones.get_child(0) as Node3D).global_position + Vector3.UP * 0.8
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(middle + Vector3.UP * 12.0, middle)
	var hit: Dictionary = _course.get_world_3d().direct_space_state.intersect_ray(ray)
	assert_dict(hit).is_not_empty()
	assert_object(hit["collider"]).is_same(stones)
	assert_int(stones.collision_layer & _controller.collision_mask).is_not_equal(0)
	assert_str(String(stones.get_meta(&"surface"))).is_equal("concrete")


## The land's edge lies under the training course, where guards walk.
func test_the_ground_has_a_height_everywhere() -> void:
	(_gate.get_node("Door") as Door).open(_controller)
	await _ticks(3)
	var body: RID = (_gate.forest.get_node("Terrain") as Terrain3D).collision.get_rid()
	assert_int(PhysicsServer3D.body_get_shape_count(body)).is_equal(4)
	for i: int in PhysicsServer3D.body_get_shape_count(body):
		var heights: PackedFloat32Array = PhysicsServer3D.shape_get_data(PhysicsServer3D.body_get_shape(body, i))["heights"]
		assert_int(Array(heights).filter(func(height: float) -> bool: return is_nan(height)).size()).is_equal(0)


## Lamps keep their shadows only while no plant uses Godot's own clock.
func test_plants_sway_without_the_engines_clock() -> void:
	(_gate.get_node("Door") as Door).open(_controller)
	await _ticks(3)
	var plants: Undergrowth = _gate.forest.get_node("Undergrowth")
	var clock: RegEx = RegEx.create_from_string("(?m)^(?!\\s*//).*\\bTIME\\b")
	for material: ShaderMaterial in plants.materials + [plants.needles]:
		assert_object(clock.search(material.shader.code)).is_null()
	assert_object(clock.search(FileAccess.get_file_as_string("res://arena/forest/bend.gdshaderinc"))).is_null()
	var before: float = plants.needles.get_shader_parameter(&"wind_time")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(plants.needles.get_shader_parameter(&"wind_time")).is_greater(before)
