extends GdUnitTestSuite
## Task 7: mission loop, new checkpoint schema, Game flow.
## - Terminal hold is 4 s on `interact_use` (G); objectives come from
##   data/missions/m1_prototype.tres; extraction ends the mission.
## - Death drives the real PLAYING -> MISSION_END transition (Task 4 proved
##   emission + the live Game connection only; execution is owned here).
## - New checkpoint schema 5 over SlotData/GameData/mission/guard/world state.
##   Schema <= 4 payloads are rejected explicitly, never half-loaded.
## - Mid-reload and mid-jam-clear round-trips: reload re-enters clean, jam
##   restores jammed-but-clearable (never bricked, never silently cleared).

const COURSE_SCENE: PackedScene = preload("res://arena/movement_course.tscn")
const CORE_SCENE: PackedScene = preload("res://scenes/core.tscn")

var _arena: Node3D
var _courses: Array[Node] = []
var _disposables: Array[Node] = []
var _game_data: Resource


func before_test() -> void:
	# A clean machine has no saves folder yet; two tests write a save file directly.
	DirAccess.make_dir_recursive_absolute(Saves.PATH.get_base_dir())
	Saves.delete_checkpoint()
	Saves.pending = {}
	Mission.start(MissionDefinition.new())
	_game_data = load("res://resources/GameData.tres")
	_game_data.set("health", 100.0)
	_game_data.set("damage", false)
	_game_data.set("isCrouching", false)
	_game_data.set("isAiming", false)
	_game_data.set("isFiring", false)
	_game_data.set("isReloading", false)
	_game_data.set("isClearing", false)
	_game_data.set("isChecking", false)
	_game_data.set("isInserting", false)
	_game_data.set("firemode", 1)
	_game_data.set("freeze", false)
	_game_data.set("isDead", false)
	_arena = auto_free(Node3D.new())
	add_child(_arena)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(60.0, 1.0, 60.0)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_arena.add_child(floor_body)
	Log.min_level = Log.Level.ERROR


func after_test() -> void:
	Input.action_release(&"interact_use")
	Input.action_release(&"reload")
	Log.min_level = Log.Level.DEBUG if OS.is_debug_build() else Log.Level.INFO
	for course: Node in _courses:
		if is_instance_valid(course):
			course.queue_free()
	_courses.clear()
	for node: Node in _disposables:
		if is_instance_valid(node):
			node.queue_free()
	_disposables.clear()
	await get_tree().process_frame
	await get_tree().physics_frame
	Saves.delete_checkpoint()
	Saves.pending = {}


func test_old_schema3_save_is_rejected_explicitly() -> void:
	var schema3: Dictionary = {
		"schema_version": 3, "mission_id": "m1_prototype",
		"objectives": {}, "player": {}, "guards": [],
	}
	var problem: String = SaveRules.problem_with(schema3)
	assert_str(problem).is_not_empty()
	assert_str(problem).contains("schema 3")
	# Never half-loaded: a schema-3 file on disk reads as no checkpoint.
	var file: FileAccess = FileAccess.open(Saves.PATH, FileAccess.WRITE)
	file.store_string(SaveRules.to_text(schema3))
	file.close()
	assert_dict(Saves.read_checkpoint()).is_empty()


func test_old_schema4_save_is_rejected_explicitly() -> void:
	var schema4: Dictionary = {
		"schema_version": 4, "mission_id": "m1_prototype",
		"objectives": {}, "player": {"health": 50.0}, "guards": [],
	}
	assert_str(SaveRules.problem_with(schema4)).is_not_empty()
	assert_str(SaveRules.problem_with(schema4)).contains("schema 4")


func test_old_schema4_save_file_is_rejected_on_disk() -> void:
	var schema4: Dictionary = {
		"schema_version": 4, "mission_id": "m1_prototype", "mission": {},
		"objectives": {"obj_reach_compound": "completed"}, "player": {"health": 50.0},
		"guards": [{"guard_id": "guard_a", "alive": false}],
	}
	var file: FileAccess = FileAccess.open(Saves.PATH, FileAccess.WRITE)
	file.store_string(SaveRules.to_text(schema4))
	file.close()
	# Never half-loaded: a schema-4 file on disk reads as no checkpoint.
	assert_dict(Saves.read_checkpoint()).is_empty()


func test_current_schema_checkpoint_is_accepted() -> void:
	var current: Dictionary = {
		"schema_version": SaveRules.SCHEMA_VERSION, "mission_id": "m1_prototype",
		"mission": {}, "objectives": {}, "player": {}, "guards": [],
	}
	assert_str(SaveRules.problem_with(current)).is_empty()


func test_checkpoint_restores_jammed_but_clearable() -> void:
	var setup1: Array = await _spawn_core(Vector3.ZERO)
	var controller1: Controller = setup1[1]
	var loadout1: Loadout = setup1[2]
	var rig1: WeaponRig = loadout1.current_rig
	assert_object(rig1).is_not_null()
	rig1.slotData.state = "Jammed"
	rig1.slotData.condition = 5
	rig1.magazines = [30, 11]
	rig1.reserveAmmo = 47
	# Snapshot mid-jam-clear: the flag is up, the jam is not yet cleared.
	_game_data.set("isClearing", true)
	var saved: Dictionary = SandboxCheckpoint.build(controller1, loadout1)
	_free_spawn(setup1)
	var setup2: Array = await _spawn_core(Vector3.ZERO)
	var loadout2: Loadout = setup2[2]
	SandboxCheckpoint.apply(setup2[1], loadout2, saved)
	var rig2: WeaponRig = loadout2.current_rig
	assert_object(rig2).is_not_null()
	# Jammed, but clearable: the jam survived, the stale clear flag did not
	# (a stuck isClearing would brick R; a dropped state would silently clear).
	assert_str(rig2.slotData.state).is_equal("Jammed")
	assert_int(rig2.slotData.condition).is_equal(5)
	assert_int(rig2.reserveMagazines).is_equal(2)
	assert_array(rig2.magazines).is_equal([30, 11])
	assert_int(rig2.reserveAmmo).is_equal(47)
	assert_bool(bool(_game_data.get("isClearing"))).is_false()
	# Pressing R clears it for real.
	Input.action_press(&"reload")
	await _ticks(240)
	Input.action_release(&"reload")
	assert_str(rig2.slotData.state).is_equal("")
	_free_spawn(setup2)


## A gun that is no longer in the game: the start gun as it was handed out, never with the old gun's rounds in it.
func test_save_with_a_removed_gun_gives_the_start_gun() -> void:
	var saved_rig: Dictionary = {"gun": "kp31", "amount": 70, "chamber": false, "condition": 5, "magazines": [70]}
	for profile: bool in [false, true]:
		var setup: Array = await _spawn_core(Vector3.ZERO)
		var loadout: Loadout = setup[2]
		if profile:
			SandboxCheckpoint.apply_profile(setup[1], loadout, {"health": 63.0, "rig": saved_rig})
		else:
			SandboxCheckpoint.apply(setup[1], loadout, {"position": [0.0, 0.0, 0.0], "health": 63.0, "rig": saved_rig})
		assert_str(loadout.current_gun).is_equal(loadout.start_gun)
		var slot: SlotData = loadout.current_rig.slotData
		assert_array([slot.amount, slot.chamber, slot.condition]).is_equal([30, true, 100])
		assert_array(loadout.current_rig.magazines).is_equal([30, 30, 30])
		assert_float((setup[1] as Controller).health.health).is_equal(63.0)
		_free_spawn(setup)


func test_checkpoint_round_trip_mid_reload_reenters_clean() -> void:
	var setup1: Array = await _spawn_core(Vector3.ZERO)
	var controller1: Controller = setup1[1]
	var loadout1: Loadout = setup1[2]
	var rig1: WeaponRig = loadout1.current_rig
	rig1.slotData.amount = 12
	rig1.slotData.chamber = false
	controller1.health.health = 63.0
	_game_data.set("health", 63.0)
	_apply_crouch(controller1, true)
	# Snapshot mid-reload: the reload flag is up, the mag is half-fed.
	_game_data.set("isReloading", true)
	var saved: Dictionary = SandboxCheckpoint.build(controller1, loadout1)
	_free_spawn(setup1)
	var setup2: Array = await _spawn_core(Vector3(5.0, 0.0, 5.0))
	var controller2: Controller = setup2[1]
	var loadout2: Loadout = setup2[2]
	SandboxCheckpoint.apply(controller2, loadout2, saved)
	var rig2: WeaponRig = loadout2.current_rig
	assert_int(rig2.slotData.amount).is_equal(12)
	assert_bool(rig2.slotData.chamber).is_false()
	assert_float(controller2.health.health).is_equal(63.0)
	# Position and stance came back; transient action flags did not.
	assert_vector(controller2.global_position).is_equal_approx(Vector3.ZERO, Vector3(0.05, 0.05, 0.05))
	assert_bool(bool(_game_data.get("isCrouching"))).is_true()
	assert_bool(bool(_game_data.get("isReloading"))).is_false()
	assert_bool(bool(_game_data.get("isClearing"))).is_false()
	assert_bool(bool(_game_data.get("isFiring"))).is_false()
	_free_spawn(setup2)


func test_checkpoint_load_restores_hud_ammo_chamber_mode() -> void:
	var setup1: Array = await _spawn_core(Vector3.ZERO)
	var controller1: Controller = setup1[1]
	var loadout1: Loadout = setup1[2]
	var rig1: WeaponRig = loadout1.current_rig
	assert_object(rig1).is_not_null()
	rig1.slotData.amount = 17
	rig1.slotData.chamber = true
	rig1.slotData.mode = 2
	rig1.slotData.condition = 42
	rig1.slotData.state = ""
	# Aim held at save time: aim/PIP are transient, never persisted.
	_game_data.set("isAiming", true)
	var saved: Dictionary = SandboxCheckpoint.build(controller1, loadout1)
	_free_spawn(setup1)
	var setup2: Array = await _spawn_core(Vector3.ZERO)
	SandboxCheckpoint.apply(setup2[1], setup2[2], saved)
	var rig2: WeaponRig = (setup2[2] as Loadout).current_rig
	assert_object(rig2).is_not_null()
	# Aim transience: the live flag is cleared on load (PIP renders only while aiming).
	assert_bool(bool(_game_data.get("isAiming"))).is_false()
	# HUD-after-load via the min_hud read path (headless-safe: pure SlotData/GameData reads).
	var hud := MinHud.new()
	hud.bind(setup2[0])
	assert_str(hud.ammo_text()).is_equal("17")
	assert_int(rig2.slotData.amount).is_equal(17)
	assert_bool(rig2.slotData.chamber).is_true()
	assert_int(rig2.slotData.mode).is_equal(2)
	assert_str(hud.weapon_text()).is_equal("%s, auto, condition 42%%" % rig2.data.name)
	hud.free()
	_free_spawn(setup2)


func test_death_drives_playing_to_mission_end() -> void:
	# Empty definition: Mission.fail is a no-op, so this test owns only Game.
	Mission.start(MissionDefinition.new())
	if Game.state == GameStateMachine.State.BOOT:
		assert_bool(Game._machine.transition(GameStateMachine.State.TITLE)).is_true()
	if Game.state == GameStateMachine.State.TITLE:
		assert_bool(Game._machine.transition(GameStateMachine.State.LOADING)).is_true()
	if Game.state == GameStateMachine.State.LOADING:
		assert_bool(Game._machine.transition(GameStateMachine.State.PLAYING)).is_true()
	assert_int(Game.state).is_equal(GameStateMachine.State.PLAYING)
	EventBus.player_died.emit()
	assert_int(Game.state).is_equal(GameStateMachine.State.MISSION_END)
	assert_bool(Game._mission_succeeded).is_false()
	assert_bool(get_tree().paused).is_true()
	# Restore the resting state for later suites (TITLE unpauses, closes screens).
	Game._mission_succeeded = false
	assert_bool(Game._machine.transition(GameStateMachine.State.TITLE)).is_true()
	assert_bool(get_tree().paused).is_false()


func test_mission_loop_terminal_hold_and_extraction() -> void:
	var course: Node3D = COURSE_SCENE.instantiate()
	add_child(course)
	_courses.append(course)
	course.get_node("Guards").queue_free()
	await _ticks(5)
	var controller: Controller = course.get_node("Core/Controller") as Controller
	controller.requireCapture = false
	assert_int(Mission.state.status_of(&"obj_reach_compound")).is_equal(MissionState.Status.ACTIVE)
	# Reach the compound: objective completes and a checkpoint is written.
	_teleport(controller, Vector3(-22.5, 0.1, -24.5), 0.0)
	await _ticks(20)
	assert_int(Mission.state.status_of(&"obj_reach_compound")).is_equal(MissionState.Status.COMPLETED)
	assert_bool(Saves.has_checkpoint()).is_true()
	var checkpoint: Dictionary = Saves.read_checkpoint()
	assert_str(checkpoint.get("mission_id", "")).is_equal("m1_prototype")
	# At the terminal, facing it. The download takes 4 s of holding G.
	var terminal: Node3D = course.get_node("Compound/Terminal01") as Node3D
	var stand: Vector3 = terminal.global_position + Vector3(1.6, 0.0, 0.3)
	stand.y = 0.1
	_teleport(controller, stand, _yaw_to_face(stand, terminal.global_position))
	await _ticks(30)
	assert_int(Mission.state.status_of(&"obj_download_data")).is_equal(MissionState.Status.ACTIVE)
	Input.action_press(&"interact_use")
	await _ticks(260)
	Input.action_release(&"interact_use")
	assert_int(Mission.state.status_of(&"obj_download_data")).is_equal(MissionState.Status.COMPLETED)
	# Extraction ends the mission successfully and clears the checkpoint.
	_teleport(controller, Vector3(25.0, 0.1, 25.0), 0.0)
	await _ticks(10)
	assert_bool(Mission.state.was_successful).is_true()
	assert_bool(Saves.has_checkpoint()).is_false()


func _spawn_core(spawn_position: Vector3) -> Array:
	var core: PlayerCore = CORE_SCENE.instantiate() as PlayerCore
	_arena.add_child(core)
	core.global_position = spawn_position
	var controller: Controller = core.get_node("Controller") as Controller
	controller.requireCapture = false
	PlayerDamageBridge.ensure_on(controller)
	var loadout := Loadout.new()
	loadout.player = core
	_arena.add_child(loadout)
	await _ticks(5)
	return [core, controller, loadout]


func _free_spawn(setup: Array) -> void:
	for node: Node in [setup[0], setup[2]]:
		if is_instance_valid(node):
			(node as Node).queue_free()
	await _ticks(2)


## Mirrors Controller.Crouch() without needing the crouch input action.
func _apply_crouch(controller: Controller, crouched: bool) -> void:
	_game_data.set("isCrouching", crouched)
	(controller.get_node("Stand") as CollisionShape3D).disabled = crouched
	(controller.get_node("Crouch") as CollisionShape3D).disabled = not crouched
	(controller.get_node("Pelvis") as Node3D).position.y = 0.5 if crouched else 1.0


func _yaw_to_face(from_position: Vector3, target: Vector3) -> float:
	var direction: Vector3 = target - from_position
	return atan2(-direction.x, -direction.z)


func _teleport(controller: Controller, position: Vector3, yaw: float) -> void:
	controller.global_position = position
	controller.rotation.y = yaw
	controller.velocity = Vector3.ZERO


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
