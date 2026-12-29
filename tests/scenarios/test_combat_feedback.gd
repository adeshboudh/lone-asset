extends GdUnitTestSuite
## The links between the player, the guards and the HUD on the real course: a safe start, footsteps guards can hear,
## counted kills, use prompt, impacts, hit marker, hurt feedback.

const COURSE: PackedScene = preload("res://arena/movement_course.tscn")

var _course: Node3D
var _core: PlayerCore
var _body: Controller
var _hud: MinHud
var _noises: Array[NoiseEvent] = []
var _sounds: Array[StringName] = []


func before_test() -> void:
	_noises.clear()
	_sounds.clear()
	_course = COURSE.instantiate()
	add_child(_course)
	_core = _course.get_node("Core")
	_body = _core.controller
	_hud = _course.get("_hud")
	EventBus.noise_emitted.connect(_on_noise)
	Audio.sound_played.connect(_on_sound)
	await _ticks(5)


func after_test() -> void:
	EventBus.noise_emitted.disconnect(_on_noise)
	Audio.sound_played.disconnect(_on_sound)
	for action: StringName in [&"forward", &"sprint"]:
		Input.action_release(action)
	Engine.time_scale = 1.0
	(load("res://resources/GameData.tres") as GameData).isCrouching = false
	_course.free()
	Platform.release_mouse()


## A full patrol lap is about 40 s. Ran at 4x.
func test_player_who_does_nothing_at_the_start_is_not_noticed() -> void:
	Engine.time_scale = 4.0
	var highest: float = 0.0
	var guards: Array[Node] = get_tree().get_nodes_in_group(&"guards")
	assert_int(guards.size()).is_equal(3)
	var start: float = (guards[0] as Guard).time
	while (guards[0] as Guard).time - start < 45.0:
		await get_tree().physics_frame
		for guard: Guard in guards:
			highest = maxf(highest, guard.suspicion.value)
	assert_float(highest).is_equal(0.0)
	assert_float(_body.health.health).is_equal(100.0)


func test_steps_make_noise_by_stance_and_landing_too() -> void:
	_remove_guards()
	_body.global_position = Vector3(12.0, 0.0, 20.0)  # open floor ahead
	Input.action_press(&"forward")
	await _ticks(90)
	var walk: NoiseEvent = _first_noise(NoiseEvent.FOOTSTEP_WALK)
	assert_object(walk).is_not_null()
	assert_float(walk.radius_m).is_equal(NoiseSystem.profiles.footstep_walk_m)
	assert_object(walk.source).is_same(_body)
	Input.action_press(&"sprint")
	await _ticks(60)
	assert_object(_first_noise(NoiseEvent.FOOTSTEP_SPRINT)).is_not_null()
	Input.action_release(&"sprint")
	(load("res://resources/GameData.tres") as GameData).isCrouching = true
	await _ticks(120)
	assert_object(_first_noise(NoiseEvent.FOOTSTEP_CROUCH)).is_not_null()
	_body.PlayFootstepLand()
	assert_object(_first_noise(NoiseEvent.LANDING)).is_not_null()


func test_shooting_a_guard_counts_the_kill_and_shows_a_marker() -> void:
	var guard: Guard = _course.get_node("Guards/GuardB")
	await _aim_from(guard.global_position + Vector3(0.0, 0.0, 5.0), guard.global_position + Vector3.UP * 1.2)
	var rig: WeaponRig = (_course.get("_loadout") as Loadout).current_rig
	rig.Raycast(0.0)
	assert_float(guard.health.health).is_less(100.0)
	assert_bool(_sounds.any(func(id: StringName) -> bool: return String(id).begins_with("impact_vest"))).is_true()
	assert_float(_hud._hit_marker_remaining).is_greater(0.0)
	assert_bool(_sounds.has(&"hit_marker")).is_true()
	assert_object(guard.brain.blackboard.target).is_same(_body)
	# The gun is not under the body in core.tscn; every shot must still be traced to the player.
	assert_object(SandboxExposureBridge.shooter_of(rig)).is_same(_body)
	for i: int in 5:
		rig.Raycast(0.0)
	assert_bool(guard.is_dead).is_true()
	assert_bool(_hud._hit_marker_killed).is_true()
	assert_int(Mission.guards_eliminated).is_equal(1)


func test_shooting_a_wall_leaves_a_hole_and_a_sound() -> void:
	_remove_guards()
	var effects: ImpactEffects = get_tree().get_first_node_in_group(ImpactEffects.GROUP)
	await _aim_from(_body.global_position, _body.global_position + Vector3(0.0, 0.0, -2.0))
	((_course.get("_loadout") as Loadout).current_rig as WeaponRig).Raycast(0.0)
	assert_int(effects.mark_count()).is_equal(1)
	assert_bool(_sounds.any(func(id: StringName) -> bool: return String(id).begins_with("impact_concrete"))).is_true()


func test_shooting_a_target_dummy_hurts_it() -> void:
	_remove_guards()
	var dummy: TargetDummy = _course.get_node("Range/Dummy10m")
	await _aim_from(dummy.global_position + Vector3(0.0, 0.0, 6.0), dummy.global_position + Vector3.UP * 1.2)
	((_course.get("_loadout") as Loadout).current_rig as WeaponRig).Raycast(0.0)
	assert_float((dummy.get_node("HealthComponent") as HealthComponent).health).is_less(100.0)


func test_a_guard_sounds_different_by_where_he_is_hit() -> void:
	var guard: Guard = _course.get_node("Guards/GuardB")
	for hit: Array in [[1.62, &"impact_helmet"], [1.2, &"impact_vest"], [0.4, &"impact_body"]]:
		assert_str(ImpactEffects._body_sound(guard, guard.global_position + Vector3.UP * (hit[0] as float))).is_equal(hit[1])
	assert_str(ImpactEffects._body_sound(_body, _body.global_position)).is_empty()


func test_being_shot_flashes_and_points_at_the_shooter() -> void:
	var info: DamageInfo = DamageInfo.new()
	info.amount = 10.0
	info.source = _course.get_node("Guards/GuardA")
	(_body.health as HealthComponent).apply_damage(info)
	assert_float(_hud._hurt_flash).is_equal(1.0)
	assert_int(_hud._hits_taken.size()).is_equal(1)
	assert_bool(_sounds.has(&"impact_player")).is_true()
	assert_float(HudRules.screen_angle(Vector3.FORWARD, Vector3(0, 0, -5))).is_equal_approx(-PI * 0.5, 0.001)
	assert_float(HudRules.screen_angle(Vector3.FORWARD, Vector3(5, 0, 0))).is_equal_approx(0.0, 0.001)


func test_prompt_names_the_key_and_the_action() -> void:
	_remove_guards()
	var interactor: Interactor = _course.get("_interactor")
	assert_str(_hud.prompt_text()).is_empty()
	interactor.focus = _course.get_node("Compound/DoorSouth").find_child("Interactable")
	assert_str(_hud.prompt_text()).is_equal("[F]  Open")
	interactor.focus = _course.get_node("Compound/Terminal01").find_child("Interactable")
	assert_str(_hud.prompt_text()).is_equal("Hold [F]  Download data")
	interactor.focus = null


## Stands the player at `from`, looking at `target`, and lets the camera and the gun catch up.
func _aim_from(from: Vector3, target: Vector3) -> void:
	_body.global_position = from
	_body.look_at(Vector3(target.x, from.y, target.z))
	await _ticks(30)
	var to_target: Vector3 = target - _core.get_camera().global_position
	(_body.head as Node3D).rotation.x = atan2(to_target.y, Vector2(to_target.x, to_target.z).length())
	await _ticks(30)


func _remove_guards() -> void:
	_course.get_node("Guards").free()


func _first_noise(type: StringName) -> NoiseEvent:
	for event: NoiseEvent in _noises:
		if event.type == type:
			return event
	return null


func _on_noise(event: NoiseEvent) -> void:
	_noises.append(event)


func _on_sound(id: StringName, _bus: StringName) -> void:
	_sounds.append(id)


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
