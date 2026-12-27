extends GdUnitTestSuite
## Task 4: damage both directions. The sandbox raycast shape
## `take_hit(damage, hit_point, hit_distance)` hurts guards through the shim,
## guard fire plus sandbox fall damage share one player HP pool with no
## double-count, and player death emits EventBus.player_died (kept Game flow).
## Guard fire is asserted against both sandbox capsule poses (stand r0.3/h1.85,
## crouch r0.3/h1.2 — Review Focus row 3).

const CORE_SCENE_PATH: String = "res://scenes/core.tscn"
const GUARD_SCENE_PATH: String = "res://game/ai/guard/guard.tscn"

## Guard rifle stats (data/weapons/rifle_guard.tres): flat damage per hit.
const GUARD_DAMAGE: float = 12.0
## Stand capsule: 1.85 m tall, so the chest ray-aim point sits at 0.925 m.
const STAND_CHEST_Y: float = 0.925
## Crouch capsule: 1.2 m tall, chest at 0.6 m.
const CROUCH_CHEST_Y: float = 0.6

var _arena: Node3D
var _game_data: Resource


func before_test() -> void:
	_game_data = load("res://resources/GameData.tres")
	_arena = auto_free(Node3D.new())
	add_child(_arena)

	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(60.0, 1.0, 60.0)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_arena.add_child(floor_body)

	var navmesh: NavigationMesh = NavigationMesh.new()
	navmesh.vertices = PackedVector3Array([Vector3(-20, 0, -20), Vector3(20, 0, -20), Vector3(20, 0, 20), Vector3(-20, 0, 20)])
	navmesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.navigation_mesh = navmesh
	_arena.add_child(region)

	var lighting: LevelLighting = LevelLighting.new()
	lighting.ambient_light_level = 1.0
	_arena.add_child(lighting)

	Log.min_level = Log.Level.ERROR
	_game_data.set("health", 100.0)
	_game_data.set("damage", false)
	_game_data.set("isCrouching", false)
	await _ticks(5)


func after_test() -> void:
	Log.min_level = Log.Level.DEBUG if OS.is_debug_build() else Log.Level.INFO


func test_sandbox_raycast_damages_guard_through_shim() -> void:
	var guard: Guard = await _spawn_guard(Vector3.ZERO)
	var before: float = guard.health.health
	guard.take_hit(40.0, guard.global_position + Vector3(0.0, 1.19, 0.0), 10.0)
	assert_float(guard.health.health).is_less(before)
	# Torso band (0.88–1.50 m): flat 40 damage through the default table.
	assert_float(guard.health.health).is_equal_approx(before - 40.0, 0.01)


func test_one_bolt_gun_round_to_the_torso_kills_a_guard() -> void:
	for id: String in ["mosin", "m28", "m28mod"]:
		var guard: Guard = await _spawn_guard(Vector3.ZERO)
		var data: WeaponData = load(Loadout.GUNS[id]["data"])
		guard.take_hit(data.damage, guard.global_position + Vector3(0.0, 1.19, 0.0), 60.0)
		assert_bool(guard.is_dead).override_failure_message(id).is_true()
		guard.free()


## The whole path: the fire action, the rig's own ray and mask, the guard's shapes. The ray starts at the barrel
## inside the player's reach, so this also proves the player's own body does not stop the bullet.
func test_firing_the_gun_kills_a_guard() -> void:
	for distance: float in [6.0, 1.2]:
		var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, 0.0))
		var loadout: Loadout = Loadout.new()
		loadout.player = controller.get_parent()
		add_child(loadout)  # equips the start gun (AK-12) where the game holds it
		var rig: WeaponRig = loadout.current_rig
		_game_data.set("freeze", false)
		await _ticks(30)
		var ray: RayCast3D = rig.raycast
		var forward: Vector3 = ray.global_basis.z.normalized()
		var spot: Vector3 = ray.global_position + forward * distance
		var guard: Guard = await _spawn_guard(Vector3(spot.x, spot.y - 1.19, spot.z))
		guard.set_physics_process(false)
		var shots: int = 0
		while not guard.is_dead and shots < 5:
			guard.global_position = ray.global_position + ray.global_basis.z.normalized() * distance - Vector3(0.0, 1.19, 0.0)
			await _ticks(1)
			Input.action_press(&"fire")
			await _ticks(2)
			Input.action_release(&"fire")
			await _ticks(12)
			shots += 1
		assert_bool(guard.is_dead).is_true()
		# 40 damage to the torso of a 100 health guard: three rounds.
		assert_int(shots).is_equal(3)
		assert_float(controller.health.health).is_equal_approx(100.0, 0.01)
		guard.free()
		loadout.free()
		controller.get_parent().free()


func test_guard_fire_kills_player_and_routes_death() -> void:
	var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, 8.0))
	var guard: Guard = await _spawn_guard(Vector3.ZERO)
	var died: Array[bool] = [false]
	var on_died: Callable = func() -> void: died[0] = true
	EventBus.player_died.connect(on_died)
	var chest: Vector3 = controller.global_position + Vector3(0.0, STAND_CHEST_Y, 0.0)
	for i: int in 20:
		guard.weapon.update(0.12, true, chest, 0.0)
		if controller.health.is_dead:
			break
	EventBus.player_died.disconnect(on_died)
	assert_bool(died[0]).is_true()
	assert_bool(controller.health.is_dead).is_true()
	# The kept Game flow still listens: death reaches the game-over path.
	# Task 4 proves emission + the live Game connection; driving the full
	# PLAYING → MISSION_END transition is Task 7's (mission/flow restore owns it).
	assert_bool(EventBus.player_died.is_connected(Game._on_player_died)).is_true()


func test_guard_fire_hits_standing_player_capsule() -> void:
	var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, -8.0))
	var guard: Guard = await _spawn_guard(Vector3.ZERO)
	assert_float(controller.perception_points()[0].y - controller.global_position.y).is_equal_approx(1.85, 0.05)
	var before: float = controller.health.health
	guard.weapon.update(0.15, true, controller.global_position + Vector3(0.0, STAND_CHEST_Y, 0.0), 0.0)
	await _ticks(2)
	assert_float(controller.health.health).is_equal_approx(before - GUARD_DAMAGE, 0.01)


func test_guard_fire_hits_crouching_player_capsule() -> void:
	var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, -8.0))
	await _crouch(controller)
	var guard: Guard = await _spawn_guard(Vector3.ZERO)
	assert_float(controller.perception_points()[0].y - controller.global_position.y).is_equal_approx(1.2, 0.05)
	var before: float = controller.health.health
	guard.weapon.update(0.15, true, controller.global_position + Vector3(0.0, CROUCH_CHEST_Y, 0.0), 0.0)
	await _ticks(2)
	assert_float(controller.health.health).is_equal_approx(before - GUARD_DAMAGE, 0.01)


func test_fall_and_bullets_share_one_pool_without_double_count() -> void:
	var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, -8.0))
	var health: HealthComponent = controller.health
	(controller.get_node("Character") as Node).call("FallDamage", 6.0)
	await _ticks(3)
	# The sandbox fall took 5–20 HP off the shared pool exactly once.
	assert_float(health.health).is_less(100.0)
	assert_float(health.health).is_greater(70.0)
	assert_float(_game_data.get("health")).is_equal_approx(health.health, 0.01)
	# A bullet then removes exactly its damage: no fall echo, no double apply.
	var before: float = health.health
	var info: DamageInfo = DamageInfo.new()
	info.type = &"ballistic"
	info.amount = 10.0
	info.hit_position = controller.global_position + Vector3(0.0, STAND_CHEST_Y, 0.0)
	health.apply_damage(info)
	await _ticks(3)
	assert_float(health.health).is_equal_approx(before - 10.0, 0.01)
	assert_float(_game_data.get("health")).is_equal_approx(health.health, 0.01)


## Task 5: hearing. A real PlayFire past a listener emits exactly one
## NoiseSystem event of the right class: integrally-suppressed MP5SD (and a
## fitted suppressor) use the 14–18 m quiet class, a loud AK-12 the 80 m
## class. The tail rides with the pair (no second event), the origin is the
## rig's References/Muzzle, the shot flashes exposure full, and guard
## suspicion follows the unchanged rules (quiet +35, loud heard far = 80).

func test_mp5sd_shot_noise_is_quiet_class() -> void:
	var guard: Guard = await _spawn_guard(Vector3.ZERO)
	var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, 8.0))
	var rig: WeaponRig = await _spawn_rig(controller, "res://weapons/mp5sd/mp5sd_rig.tscn")
	var heard: Array[NoiseEvent] = []
	var record: Callable = func(event: NoiseEvent) -> void: heard.append(event)
	EventBus.noise_emitted.connect(record)
	rig.PlayFire()
	EventBus.noise_emitted.disconnect(record)
	assert_int(heard.size()).is_equal(1)
	assert_str(heard[0].type).is_equal(NoiseEvent.SHOT_SUPPRESSED)
	assert_float(heard[0].radius_m).is_greater_equal(14.0)
	assert_float(heard[0].radius_m).is_less_equal(18.0)
	assert_vector(heard[0].position).is_equal(rig.muzzle.global_position)
	# The muzzle flash exposes fully, and the nearby guard heard the quiet class.
	assert_float(controller.exposure.exposure).is_equal(1.0)
	assert_float(guard.suspicion.value).is_equal(35.0)
	assert_str(String(guard.brain.blackboard.alerted_by)).is_equal("noise")


func test_loud_ak12_shot_noise_is_loud_class() -> void:
	var guard: Guard = await _spawn_guard(Vector3.ZERO)
	var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, -60.0))
	var rig: WeaponRig = await _spawn_rig(controller, "res://weapons/ak12/ak12_rig.tscn")
	var heard: Array[NoiseEvent] = []
	var record: Callable = func(event: NoiseEvent) -> void: heard.append(event)
	EventBus.noise_emitted.connect(record)
	rig.PlayFire()
	EventBus.noise_emitted.disconnect(record)
	assert_int(heard.size()).is_equal(1)
	assert_str(heard[0].type).is_equal(NoiseEvent.SHOT)
	assert_float(heard[0].radius_m).is_equal(80.0)
	assert_float(guard.suspicion.value).is_equal(80.0)
	assert_str(String(guard.brain.blackboard.alerted_by)).is_equal("noise")


func test_fitted_suppressor_shot_is_quiet() -> void:
	var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, 8.0))
	var rig: WeaponRig = await _spawn_rig(controller, "res://weapons/ak12/ak12_rig.tscn")
	rig.activeMuzzle = rig.attachments.get_node("PBS")
	rig.UpdateMuzzlePosition()
	var heard: Array[NoiseEvent] = []
	var record: Callable = func(event: NoiseEvent) -> void: heard.append(event)
	EventBus.noise_emitted.connect(record)
	rig.PlayFire()
	EventBus.noise_emitted.disconnect(record)
	assert_int(heard.size()).is_equal(1)
	assert_str(heard[0].type).is_equal(NoiseEvent.SHOT_SUPPRESSED)
	assert_float(heard[0].radius_m).is_less_equal(18.0)


func test_shot_and_tail_emit_a_single_noise() -> void:
	var controller: Controller = await _spawn_player(Vector3(0.0, 0.0, 8.0))
	var rig: WeaponRig = await _spawn_rig(controller, "res://weapons/ak12/ak12_rig.tscn")
	var heard: Array[NoiseEvent] = []
	var record: Callable = func(event: NoiseEvent) -> void: heard.append(event)
	EventBus.noise_emitted.connect(record)
	rig.PlayFire()
	rig.PlayTail()
	EventBus.noise_emitted.disconnect(record)
	assert_int(heard.size()).is_equal(1)


func _spawn_rig(controller: Controller, rig_scene: String) -> WeaponRig:
	var packed: PackedScene = load(rig_scene)
	assert_object(packed).is_not_null()
	var rig: WeaponRig = packed.instantiate() as WeaponRig
	controller.add_child(rig)
	await _ticks(5)
	return rig


func _spawn_player(spawn_position: Vector3) -> Controller:
	var packed: PackedScene = load(CORE_SCENE_PATH)
	assert_object(packed).is_not_null()
	var core: Node3D = packed.instantiate() as Node3D
	_arena.add_child(core)
	core.global_position = spawn_position
	var controller: Controller = core.get_node("Controller") as Controller
	controller.requireCapture = false
	PlayerDamageBridge.ensure_on(controller)
	_game_data.set("health", 100.0)
	controller.health.reset()
	await _ticks(5)
	return controller


## No patrol route: the guard stands still, so only the explicit shots land.
func _spawn_guard(spawn_position: Vector3) -> Guard:
	var packed: PackedScene = load(GUARD_SCENE_PATH)
	assert_object(packed).is_not_null()
	var guard: Guard = packed.instantiate() as Guard
	_arena.add_child(guard)
	guard.global_position = spawn_position
	await _ticks(5)
	return guard


## Mirrors Controller.Crouch() without needing the crouch input action.
func _crouch(controller: Controller) -> void:
	_game_data.set("isCrouching", true)
	(controller.get_node("Stand") as CollisionShape3D).disabled = true
	(controller.get_node("Crouch") as CollisionShape3D).disabled = false
	(controller.get_node("Pelvis") as Node3D).position.y = 0.5
	await _ticks(2)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
