extends GdUnitTestSuite
## The HUD on the real course: guard arcs, the spotted banner, spare magazines, the objective marker, and the 1080p fit.

const COURSE: PackedScene = preload("res://arena/movement_course.tscn")

var _course: Node3D
var _core: PlayerCore
var _hud: MinHud


func before_test() -> void:
	_course = COURSE.instantiate()
	add_child(_course)
	_core = _course.get_node("Core")
	_hud = _course.get("_hud")
	await _frames(5)
	# Guards only do what the test says.
	_course.get_node("Guards").process_mode = Node.PROCESS_MODE_DISABLED


func after_test() -> void:
	_course.free()
	Platform.release_mouse()


func test_arcs_follow_each_guard() -> void:
	assert_array(_hud._alerts).is_empty()
	var guard: Guard = _course.get_node("Guards/GuardA")
	guard.suspicion.set_value(30.0)
	await _frames(2)
	assert_int(_hud._alerts.size()).is_equal(1)
	assert_int(_hud._alerts[0]["alert"]).is_equal(HudRules.Alert.NOTICING)
	assert_float(_hud._alerts[0]["fill"]).is_equal_approx(0.3, 0.001)
	assert_bool(_hud._banner.visible).is_false()
	guard.on_player_seen(_core.controller, 1.0, 3.0, PerceptionRules.Cone.PRIMARY, 0.1)
	guard.suspicion.set_value(100.0)
	guard.brain.transition_to(GuardState.COMBAT)
	await _frames(2)
	assert_bool(_hud.is_spotted()).is_true()
	assert_bool(_hud._banner.visible).is_true()
	guard.brain.transition_to(GuardState.DEAD)
	await _frames(2)
	assert_array(_hud._alerts).is_empty()
	assert_bool(_hud._banner.visible).is_false()


func test_spare_magazines_and_reload_prompt() -> void:
	var rig: WeaponRig = (_course.get("_loadout") as Loadout).current_rig
	assert_int(_hud._spare).is_equal(rig.reserveMagazines)
	assert_str(_hud.ammo_prompt_text()).is_empty()
	rig.slotData.amount = 2
	assert_str(_hud.ammo_prompt_text()).is_equal("[R]  Reload")
	var before: int = rig.reserveMagazines
	rig.GetMagazine(false)  # as after an empty magazine: nothing goes back
	await _frames(2)
	assert_int(_hud._spare).is_equal(before - 1)
	assert_int(_hud._spare_max).is_equal(before)
	rig.reserveMagazines = 0
	rig.slotData.amount = 0
	assert_str(_hud.ammo_prompt_text()).is_equal("Out of ammo")


func test_marker_moves_to_the_next_objective() -> void:
	assert_object(_hud._marker_target).is_same(_course.get_node("Compound/CompoundInner"))
	EventBus.trigger_entered.emit(&"compound_inner")
	await _frames(2)
	assert_object(_hud._marker_target).is_same(_course.get_node("Compound/Terminal01"))
	EventBus.interaction_completed.emit(&"terminal_01", _core.controller)
	await _frames(2)
	assert_object(_hud._marker_target).is_same(_course.get_node("ExtractionZone"))


## The cross covers where a shot can land: steady while standing still, wider with the kick of a shot, then back.
func test_crosshair_opens_with_recoil() -> void:
	await _ticks(90)
	var rested: float = _hud._cross_gap
	await _ticks(90)
	assert_float(_hud._cross_gap).is_equal_approx(rested, 2.0)
	(_course.get("_loadout") as Loadout).current_rig.recoil.ApplyRecoil()
	var widest: float = 0.0
	for i: int in 20:
		await _ticks(1)
		widest = maxf(widest, _hud._cross_gap)
	assert_float(widest).is_greater(rested + 3.0)
	await _ticks(90)
	assert_float(_hud._cross_gap).is_equal_approx(rested, 2.0)


## Fullest state: a long gun line, a failed bonus, spotted, low ammo.
func test_everything_stays_inside_the_margin() -> void:
	# The headless window is not 16:9, so the HUD gets a viewport of the size it is designed for.
	var viewport: SubViewport = auto_free(SubViewport.new())
	viewport.size = Vector2i(1920, 1080)
	add_child(viewport)
	_hud.reparent(viewport)
	var rig: WeaponRig = (_course.get("_loadout") as Loadout).current_rig
	rig.slotData.amount = 2
	rig.slotData.chamber = false
	rig.slotData.condition = 40
	Mission.state.on_combat_reached()
	EventBus.trigger_entered.emit(&"compound_inner")
	await _frames(3)
	_hud._banner.visible = true
	var screen: Vector2 = _hud._overlay.size
	assert_vector(screen).is_equal(Vector2(1920, 1080))
	var safe: Rect2 = Rect2(Vector2.ZERO, screen).grow(-MinHud.MARGIN)
	for control: Control in [_hud._objective, _hud._optional, _hud._health, _hud._health_bar, _hud._stance, _hud._rounds,
			_hud._pips, _hud._weapon, _hud._banner]:
		assert_bool(safe.grow(0.5).encloses(control.get_global_rect())).override_failure_message(
			"%s leaves the margin: %s" % [control, control.get_global_rect()]).is_true()
	assert_float(_hud._hint.get_global_rect().end.y).is_less_equal(safe.end.y)
	_hud.reparent(_course)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


## Physics ticks: the gun layers move on these, and headless drawing runs much faster.
func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
	await get_tree().process_frame
