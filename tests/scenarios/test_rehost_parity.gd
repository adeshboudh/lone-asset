extends GdUnitTestSuite
## Task 8 parity: the rehosted sandbox rig sits at the sandbox hip pose and
## apparent size, and the graybox carries two 25 m validation plates.
##
## The pose is READ FROM THE LIVE RIG (the equipped WeaponRig instance after
## physics settle), never from a hardcoded data path: the gun is resolved
## through the game's own Loadout registry, the data pose from the live rig's
## `data`, and the runtime pose from its live Handling node. The only
## literals are the sandbox measurements from the brief.
## Pixel-vs-sandbox-capture judgment is the developer's playtest, not this
## file (see docs/handoff.md for the capture procedure).

## Sandbox measurement (brief): the AK-12 high-stance pose.
const SANDBOX_HIGH_POSE: Vector3 = Vector3(0.05, -0.06, -0.14)
const DATA_TOLERANCE: Vector3 = Vector3(0.01, 0.01, 0.01)
## The Handling node sits under the 180-degree Manager mount, so its local
## pose mirrors the data pose on x/z (Handling.gd eases toward
## (-target.x, target.y, -target.z)); settle noise gets a wider band.
const RUNTIME_TOLERANCE: Vector3 = Vector3(0.02, 0.02, 0.02)
const SETTLE_TICKS: int = 60

const COURSE_PATH: String = "res://arena/movement_course.tscn"
const PLATE_DISTANCE_M: float = 25.0
const PLATE_DISTANCE_TOLERANCE: float = 0.5

var _game_data: Resource


func before_test() -> void:
	_game_data = load("res://resources/GameData.tres")
	# At rest: no aim, run, reload, check or freeze, so
	# WeaponHandling() holds the high pose (Handling.gd priority order).
	_game_data.set("isAiming", false)
	_game_data.set("isCanted", false)
	_game_data.set("isRunning", false)
	_game_data.set("isReloading", false)
	_game_data.set("isChecking", false)
	_game_data.set("isClearing", false)
	_game_data.set("freeze", false)


func after_test() -> void:
	Input.action_release(&"aim")
	_game_data.set("isAiming", false)
	_game_data.set("isFiring", false)
	_game_data.set("isScoped", false)
	_game_data.set("PIP", false)
	_game_data.set("freeze", false)


func test_hip_pose_matches_sandbox_high_within_tolerance() -> void:
	var rig: WeaponRig = await _settle_start_rig()
	var high_pose: Vector3 = rig.data.get("highPosition")
	assert_vector(high_pose).is_equal_approx(SANDBOX_HIGH_POSE, DATA_TOLERANCE)


func test_settled_handling_pose_matches_live_data_pose() -> void:
	var rig: WeaponRig = await _settle_start_rig()
	var high_pose: Vector3 = rig.data.get("highPosition")
	# Expected runtime pose derived FROM THE LIVE DATA (mirrored under the
	# Manager mount), not from a second literal. Every resting gun is also
	# moved by the shared hip offset, so it covers less of the view.
	var pose: GunPoseSettings = load("res://data/weapons/gun_pose.tres")
	high_pose += pose.hip_offset
	var expected := Vector3(-high_pose.x, high_pose.y, -high_pose.z)
	var handling: Node3D = rig.get_node("Handling") as Node3D
	assert_object(handling).is_not_null()
	assert_vector(handling.position).is_equal_approx(expected, RUNTIME_TOLERANCE)


func test_aimed_gun_ignores_the_hip_offset() -> void:
	var rig: WeaponRig = await _settle_start_rig()
	var handling: Node3D = rig.get_node("Handling") as Node3D
	assert_float(absf(handling.position.x)).is_greater(0.05)
	Input.action_press(&"aim")
	await _ticks(SETTLE_TICKS)
	assert_float(handling.position.x).is_equal_approx(0.0, 0.005)


func test_rig_scale_and_camera_fov_preserve_apparent_size() -> void:
	var core: PlayerCore = await _spawn_core(Vector3.ZERO)
	var loadout: Loadout = _spawn_loadout(core)
	await _ticks(SETTLE_TICKS)
	var rig: WeaponRig = loadout.current_rig
	assert_object(rig).is_not_null()
	if rig == null:
		return
	# No rescale on rehost: the sandbox rig keeps unit scale.
	assert_vector(rig.scale).is_equal_approx(Vector3.ONE, Vector3(0.001, 0.001, 0.001))
	# Apparent size leg: sandbox FOV 70 (Camera eases toward GameData.baseFOV;
	# at t=0 it still reads the engine default, so settle first).
	assert_float((core.get_node("Camera") as Camera3D).fov).is_equal_approx(70.0, 0.5)


func test_validation_plates_at_25m_are_not_gameplay() -> void:
	var course: Node3D = _course_instance()
	var firing: Node3D = course.get_node_or_null("Geometry/FiringLine") as Node3D
	assert_object(firing).is_not_null()
	if firing == null:
		return
	var found: int = 0
	for plate_name: String in ["ValidationPlateA", "ValidationPlateB"]:
		var plate: Node3D = course.get_node_or_null("ValidationPlates/" + plate_name) as Node3D
		assert_object(plate).is_not_null()
		if plate == null:
			continue
		found += 1
		var flat: Vector2 = Vector2(
			plate.global_position.x - firing.global_position.x,
			plate.global_position.z - firing.global_position.z)
		assert_float(flat.length()).is_equal_approx(PLATE_DISTANCE_M, PLATE_DISTANCE_TOLERANCE)
		# Validation targets, NOT gameplay: no hit-react script, no mission
		# wiring, no navmesh membership.
		assert_bool(plate.has_method("take_hit")).is_false()
		assert_bool(plate.is_in_group("navigation_geometry")).is_false()
	assert_int(found).is_equal(2)


## Spawn a live sandbox core plus its start-gun rig (resolved through the
## Loadout registry — no rig scene path here) and let the Handling ease
## converge on the high pose.
func _settle_start_rig() -> WeaponRig:
	var core: PlayerCore = await _spawn_core(Vector3.ZERO)
	var loadout: Loadout = _spawn_loadout(core)
	await _ticks(SETTLE_TICKS)
	return loadout.current_rig


## A live sandbox core in a bare arena fixture (Task 6 pattern): floor for
## the capsule, full ambient so no light state leaks, free mouse for headless.
func _spawn_core(spawn_position: Vector3) -> PlayerCore:
	var fixture: Node3D = auto_free(Node3D.new())
	add_child(fixture)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(60.0, 1.0, 60.0)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	fixture.add_child(floor_body)
	var lighting: LevelLighting = LevelLighting.new()
	lighting.ambient_light_level = 1.0
	fixture.add_child(lighting)
	var packed: PackedScene = load("res://scenes/core.tscn")
	assert_object(packed).is_not_null()
	var core: PlayerCore = packed.instantiate() as PlayerCore
	fixture.add_child(core)
	core.global_position = spawn_position
	var controller: Controller = core.controller
	controller.requireCapture = false
	await _ticks(5)
	return core


func _spawn_loadout(core: PlayerCore) -> Loadout:
	var loadout: Loadout = auto_free(Loadout.new())
	loadout.player = core
	add_child(loadout)  # _ready equips the start gun through GUNS, full magazine
	return loadout


func _course_instance() -> Node3D:
	var packed: PackedScene = load(COURSE_PATH)
	assert_object(packed).is_not_null()
	var course: Node3D = packed.instantiate() as Node3D
	auto_free(course)
	add_child(course)
	return course


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
