extends GdUnitTestSuite
## Task 2 boot check: the sandbox character stack boots inside the rehost.
## core.tscn must carry the sandbox Controller + Camera (baseFOV 70) and the
## merged input map must expose the sandbox character verbs plus interact_use.


func test_core_boots_with_sandbox_camera_and_mixer() -> void:
	# Runtime load(), not preload(): preloading core.tscn makes gdUnit discovery
	# compile the sandbox chain and abort the whole run with 105 while warnings persist.
	var packed: PackedScene = load("res://scenes/core.tscn")
	assert_object(packed).is_not_null()
	var core: Node3D = packed.instantiate()
	auto_free(core)
	add_child(core)
	assert_object(core.get_node_or_null("Controller")).is_not_null()
	# Camera eases toward GameData.baseFOV (70) in _physics_process; at t=0 it
	# still reads the engine default (75), so run physics frames first.
	for i: int in 60:
		await get_tree().physics_frame
	assert_float((core.get_node("Camera") as Camera3D).fov).is_equal_approx(70.0, 0.5)
	assert_bool(InputMap.has_action(&"inspect")).is_true()
	assert_bool(InputMap.has_action(&"interact_use")).is_true()
	# Fix round 1 (controller ruling): interact_use lives on G (physical 71),
	# NOT on E — sandbox lean_R owns E (physical 69) and must be the only E consumer.
	assert_bool(InputMap.has_action(&"lean_R")).is_true()
	assert_bool(_uses_key(InputMap.action_get_events(&"interact_use"), KEY_G)).is_true()
	assert_bool(_uses_key(InputMap.action_get_events(&"interact_use"), KEY_E)).is_false()
	assert_bool(_uses_key(InputMap.action_get_events(&"lean_R"), KEY_E)).is_true()


## True when any event in the action binds the given physical keycode.
func _uses_key(events: Array[InputEvent], keycode: Key) -> bool:
	for event: InputEvent in events:
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false


## Task 3 arena walkthrough: the graybox course is rehomed under arena/, the
## course start instances the sandbox core, every doorway fits the sandbox
## capsule (r0.3, stand h1.85 / crouch h1.2), and the navmesh is rebaked for
## the sandbox agent radius.
const ARENA_COURSE_PATH: String = "res://arena/movement_course.tscn"
const ARENA_NAVMESH_PATH: String = "res://arena/movement_course_navmesh.tres"


func test_arena_course_rehomed_with_core_spawn() -> void:
	assert_bool(FileAccess.file_exists(ARENA_COURSE_PATH)).is_true()
	if not FileAccess.file_exists(ARENA_COURSE_PATH):
		return
	var course_text: String = FileAccess.get_file_as_string(ARENA_COURSE_PATH)
	assert_bool(course_text.contains("res://scenes/core.tscn")).is_true()
	assert_bool(course_text.contains("game/player/player.tscn")).is_false()
	assert_bool(course_text.contains("ballistics_system.gd")).is_false()
	assert_bool(course_text.contains("game/inventory/ammo_pickup.tscn")).is_false()


func test_capsule_fits_all_doorways_and_navmesh_bakes() -> void:
	var capsule: Vector3 = _sandbox_capsule_dims()
	assert_float(capsule.x).is_equal_approx(0.3, 0.01)
	assert_float(capsule.y).is_equal_approx(1.85, 0.01)
	assert_float(capsule.z).is_equal_approx(1.2, 0.01)
	assert_bool(capsule.y > capsule.z).is_true()
	assert_float(doorway_clearances_min()).is_greater_equal(2.0)
	assert_float(doorway_heights_min()).is_greater_equal(2.6)
	assert_bool(navmesh_bake_succeeds()).is_true()


func test_navmesh_rebaked_for_sandbox_agent() -> void:
	assert_bool(FileAccess.file_exists(ARENA_NAVMESH_PATH)).is_true()
	if not FileAccess.file_exists(ARENA_NAVMESH_PATH):
		return
	var navmesh: NavigationMesh = load(ARENA_NAVMESH_PATH) as NavigationMesh
	assert_object(navmesh).is_not_null()
	if navmesh == null:
		return
	assert_float(navmesh.agent_radius).is_equal_approx(0.3, 0.02)
	assert_float(navmesh.agent_height).is_equal_approx(1.85, 0.05)
	assert_bool(navmesh.get_polygon_count() > 0).is_true()


## Sandbox capsule dims read from the core.tscn sub-resources (radius, stand
## height, crouch height) — never guessed. The stand and crouch capsules are
## separate sub-resources, so assignment tracks the [sub_resource] node id
## (Capsule_stand vs Capsule_crouch), never line order.
func _sandbox_capsule_dims() -> Vector3:
	var radius: float = 0.0
	var stand_h: float = 0.0
	var crouch_h: float = 0.0
	var context: String = ""
	var core_text: String = FileAccess.get_file_as_string("res://scenes/core.tscn")
	for line: String in core_text.split("\n"):
		var stripped: String = line.strip_edges()
		if stripped.begins_with("[sub_resource"):
			if stripped.contains("Capsule_stand"):
				context = "stand"
			elif stripped.contains("Capsule_crouch"):
				context = "crouch"
			else:
				context = ""
		elif stripped.begins_with("radius = ") and context != "":
			radius = stripped.get_slice("= ", 1).to_float()
		elif stripped.begins_with("height = ") and context == "stand":
			stand_h = stripped.get_slice("= ", 1).to_float()
		elif stripped.begins_with("height = ") and context == "crouch":
			crouch_h = stripped.get_slice("= ", 1).to_float()
	return Vector3(radius, stand_h, crouch_h)


## Narrowest doorway width across the door leaf and the kit wall-door opening.
func doorway_clearances_min() -> float:
	var door: Node3D = _arena_instance("res://game/interaction/door.tscn")
	var leaf: CollisionShape3D = door.get_node("Leaf/Shape") as CollisionShape3D
	var leaf_w: float = (leaf.shape as BoxShape3D).size.x
	var wall_door: Node3D = _arena_instance("res://content/environment/pieces/wall_door_4m.tscn")
	# Snap to the millimetre: kit transforms are float32, so the exact 2.6 m
	# design value reads back as 2.5999999 without it.
	return snappedf(minf(leaf_w, _wall_door_opening_width(wall_door)), 0.001)


## Lowest doorway head clearance: door leaf top vs the kit lintel underside.
func doorway_heights_min() -> float:
	var door: Node3D = _arena_instance("res://game/interaction/door.tscn")
	var leaf: CollisionShape3D = door.get_node("Leaf/Shape") as CollisionShape3D
	var leaf_h: float = (leaf.shape as BoxShape3D).size.y
	var wall_door: Node3D = _arena_instance("res://content/environment/pieces/wall_door_4m.tscn")
	var lintel_bottom: float = 999.0
	for child: Node in wall_door.get_children():
		var shape_node: CollisionShape3D = child as CollisionShape3D
		if shape_node == null:
			continue
		var box: BoxShape3D = shape_node.shape as BoxShape3D
		if box == null or box.size.y >= 4.0:
			continue
		var bottom: float = (shape_node as Node3D).position.y - box.size.y * 0.5
		lintel_bottom = minf(lintel_bottom, bottom)
	return snappedf(minf(leaf_h, lintel_bottom), 0.001)


## Task-3 rebaked mesh: 162 polygons at the sandbox agent settings (verified
## against the pre-rehome bake — same navigation geometry, only the agent
## params changed). A hand-edited stale .tres fails here: wrong agent values
## fail the first two checks, and a geometry mismatch against an older-or-equal
## timestamp fails the freshness check.
const EXPECTED_NAVMESH_POLYGON_COUNT: int = 162


## Rebaked arena navmesh exists, carries the sandbox agent settings, and is
## either the verified bake or strictly newer than the course it was baked from.
func navmesh_bake_succeeds() -> bool:
	if not FileAccess.file_exists(ARENA_NAVMESH_PATH):
		return false
	var navmesh: NavigationMesh = load(ARENA_NAVMESH_PATH) as NavigationMesh
	if navmesh == null:
		return false
	if absf(navmesh.agent_radius - 0.3) > 0.02:
		return false
	if absf(navmesh.agent_height - 1.85) > 0.05:
		return false
	if navmesh.get_polygon_count() == EXPECTED_NAVMESH_POLYGON_COUNT:
		return true
	# A genuine rebake writes the mesh after reading the course; a stale or
	# hand-planted .tres predates it.
	return FileAccess.get_modified_time(ARENA_NAVMESH_PATH) > FileAccess.get_modified_time(ARENA_COURSE_PATH)


## Gap between the two tall kit pillars (the 4.1 m boxes); the lintel spans it.
func _wall_door_opening_width(wall_door: Node3D) -> float:
	var left_cx: float = 999.0
	var left_half: float = 0.0
	var right_cx: float = -999.0
	var right_half: float = 0.0
	for child: Node in wall_door.get_children():
		var shape_node: CollisionShape3D = child as CollisionShape3D
		if shape_node == null:
			continue
		var box: BoxShape3D = shape_node.shape as BoxShape3D
		if box == null or box.size.y < 4.0:
			continue
		var cx: float = (shape_node as Node3D).position.x
		if cx < left_cx:
			left_cx = cx
			left_half = box.size.x * 0.5
		if cx > right_cx:
			right_cx = cx
			right_half = box.size.x * 0.5
	return (right_cx - right_half) - (left_cx + left_half)


func _arena_instance(scene_path: String) -> Node3D:
	var packed: PackedScene = load(scene_path) as PackedScene
	var node: Node3D = packed.instantiate() as Node3D
	auto_free(node)
	add_child(node)
	return node


## Task 6: ui-min HUD reads live SlotData, Tab loadout equips + refills, PIP
## settles across pause. Objective text comes from the Mission autoload
## (read-only; Task 7 owns mission/flow internals); detection from the
## guards-group suspicion bands (the kept old-HUD source, simplified).
## MinHud/PipPauseBridge do not exist yet, so they are loaded dynamically:
## a static reference would fail discovery instead of failing one test.
const MIN_HUD_SCRIPT_PATH: String = "res://ui-min/min_hud.gd"
const M1_MISSION: MissionDefinition = preload("res://data/missions/m1_prototype.tres")
const AK12_RIG_SCENE: String = "res://weapons/ak12/ak12_rig.tscn"
const GUARD_SCENE_PATH: String = "res://game/ai/guard/guard.tscn"


## Aim input, PIP and freeze are shared GameData.tres flags: never leak them
## (or a paused tree) into the next test.
func after_test() -> void:
	Input.action_release(&"aim")
	var gd: Resource = load("res://resources/GameData.tres")
	gd.set("isAiming", false)
	gd.set("isFiring", false)
	gd.set("isScoped", false)
	gd.set("PIP", false)
	gd.set("freeze", false)
	get_tree().paused = false
	Game._machine.state = GameStateMachine.State.BOOT
	Game._pause_menu.close()


func test_hud_shows_slotdata_rounds_and_jam() -> void:
	var core: PlayerCore = await _t6_spawn_core(Vector3.ZERO)
	var rig: WeaponRig = await _t6_spawn_rig(core, AK12_RIG_SCENE)
	var hud_script: Script = load(MIN_HUD_SCRIPT_PATH)
	assert_object(hud_script).is_not_null()
	if hud_script == null:
		return
	var hud = hud_script.new()
	auto_free(hud)
	add_child(hud)
	hud.bind(core)
	await _t6_ticks(3)
	rig.slotData.amount = 29
	await _t6_ticks(2)
	assert_str(hud.ammo_text()).is_equal("29 / 30")
	rig.slotData.state = "Jammed"
	await _t6_ticks(2)
	assert_bool(hud.status_text().contains("JAMMED")).is_true()
	# Health follows the Task 4 shared pool.
	assert_str(hud.health_text()).is_equal(str(ceili(core.controller.health.health)))
	# Objective formatting is a pure seam (no global Mission side effects).
	var state: MissionState = MissionState.new()
	state.start(M1_MISSION)
	var first_active_text: String = ""
	for objective: ObjectiveDefinition in M1_MISSION.objectives:
		if state.status_of(objective.id) == MissionState.Status.ACTIVE:
			first_active_text = objective.text
			break
	assert_bool(first_active_text.is_empty()).is_false()
	assert_bool(hud.objective_text_for(state).contains(first_active_text)).is_true()
	# Detection mapping, then live: no guards -> UNDETECTED.
	assert_str(hud.detection_text_for(SuspicionRules.Band.COMBAT)).is_equal("COMBAT")
	assert_str(hud.detection_text()).is_equal("UNDETECTED")


func test_tab_equip_swaps_rig_and_refills() -> void:
	var core: PlayerCore = await _t6_spawn_core(Vector3.ZERO)
	var loadout: Loadout = auto_free(Loadout.new())
	loadout.player = core
	add_child(loadout)  # _ready equips the start gun (ak12, full magazine)
	await _t6_ticks(3)
	var first: WeaponRig = loadout.current_rig
	assert_object(first).is_not_null()
	if first == null:
		return
	first.slotData.amount = 5
	var menu_packed: PackedScene = load("res://scenes/loadout_menu.tscn")
	assert_object(menu_packed).is_not_null()
	var menu: LoadoutMenu = auto_free(menu_packed.instantiate() as LoadoutMenu)
	menu.loadout = loadout
	add_child(menu)
	await _t6_ticks(2)
	menu.toggle()  # the same path the Tab key drives (LoadoutMenu._unhandled_input)
	assert_bool(menu.is_open()).is_true()
	menu.toggle()
	assert_bool(menu.is_open()).is_false()
	assert_bool(loadout.equip("m4a1", "", "", "")).is_true()
	await _t6_ticks(2)
	assert_bool(is_instance_valid(first)).is_false()
	assert_object(loadout.current_rig).is_not_null()
	assert_int(core.get_mount().get_child_count()).is_equal(1)
	assert_int(loadout.current_rig.slotData.amount).is_equal(loadout.current_rig.data.magazineSize)


func test_pip_disables_across_pause() -> void:
	var core: PlayerCore = await _t6_spawn_core(Vector3.ZERO)
	var loadout: Loadout = auto_free(Loadout.new())
	loadout.player = core
	add_child(loadout)
	await _t6_ticks(3)
	assert_bool(loadout.equip("ak12", "ACOG", "", "")).is_true()
	await _t6_ticks(3)
	var rig: WeaponRig = loadout.current_rig
	assert_object(rig.activeOptic).is_not_null()
	if rig.activeOptic == null:
		return
	var viewport: SubViewport = rig.activeOptic.viewport
	assert_object(viewport).is_not_null()
	if viewport == null:
		return
	var gd: Resource = load("res://resources/GameData.tres")
	gd.set("PIP", true)
	Input.action_press(&"aim")
	await _t6_ticks(15)
	assert_bool(bool(gd.get("isAiming"))).is_true()
	assert_bool(viewport.disable_3d).is_false()
	# The real Game pause path (BOOT is forced to PLAYING directly: passing
	# through TITLE would change_scene mid-test).
	var prev_state: GameStateMachine.State = Game._machine.state
	Game._machine.state = GameStateMachine.State.PLAYING
	Game.pause()
	assert_bool(Game.state == GameStateMachine.State.PAUSED).is_true()
	# Aim is transient: cleared, never persisted; the scope view goes dark.
	assert_bool(bool(gd.get("isAiming"))).is_false()
	assert_bool(viewport.disable_3d).is_true()
	var before: Array = _t6_subviewports(core)
	# Resume without mouse capture (headless has no window to capture it).
	get_tree().paused = false
	Game._pause_menu.close()
	Game._machine.state = GameStateMachine.State.PLAYING
	Input.action_press(&"aim")
	await _t6_ticks(15)
	var after: Array = _t6_subviewports(core)
	assert_int(after.size()).is_equal(before.size())
	for node: SubViewport in before:
		assert_bool(after.has(node)).is_true()
	assert_bool(viewport.disable_3d).is_false()
	Game._machine.state = prev_state


## A live sandbox core with the Task 4 health stack, in a bare arena fixture.
func _t6_spawn_core(spawn_position: Vector3) -> PlayerCore:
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
	PlayerDamageBridge.ensure_on(controller)
	var gd: Resource = load("res://resources/GameData.tres")
	gd.set("health", 100.0)
	controller.health.reset()
	await _t6_ticks(5)
	return core


func _t6_spawn_rig(core: PlayerCore, rig_scene: String) -> WeaponRig:
	var packed: PackedScene = load(rig_scene)
	assert_object(packed).is_not_null()
	var rig: WeaponRig = packed.instantiate() as WeaponRig
	core.get_mount().add_child(rig)
	await _t6_ticks(5)
	return rig


func _t6_subviewports(core: PlayerCore) -> Array:
	var out: Array = []
	var stack: Array = [core.get_mount()]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child: Node in node.get_children():
			if child is SubViewport:
				out.append(child)
			stack.append(child)
	return out


func _t6_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
