extends GdUnitTestSuite
## The Tab inventory: it shows what the player carries, fills and empties magazines in real time, and loads the gun.

var _game_data: GameData = load("res://resources/GameData.tres")
var _akm: WeaponData = load("res://weapons/akm/AKM.tres")
var _core: PlayerCore
var _loadout: Loadout
var _screen: InventoryScreen
var _previous_state: GameStateMachine.State


func before_test() -> void:
	_previous_state = Game._machine.state
	_game_data.freeze = false
	_core = auto_free((load("res://scenes/core.tscn") as PackedScene).instantiate())
	add_child(_core)
	_core.get_node("Controller").add_to_group(&"player")  # as PlayerDamageBridge does in the level
	_loadout = auto_free(Loadout.new())
	_loadout.player = _core
	_loadout.start_gun = "rk95"
	add_child(_loadout)
	_screen = auto_free(InventoryScreen.new())
	_screen.loadout = _loadout
	add_child(_screen)
	Game._machine.state = GameStateMachine.State.PLAYING
	await _ticks(30)


func after_test() -> void:
	Input.action_release(&"interact_use")
	get_tree().paused = false
	Game._pause_menu.close()
	Game._machine.state = _previous_state
	Platform.release_mouse()
	for flag: String in ["freeze", "isReloading", "isFiring"]:
		_game_data.set(flag, false)


func test_tab_opens_it_and_tab_or_escape_closes_it_without_pausing() -> void:
	for key: Key in [KEY_TAB, KEY_ESCAPE]:
		_press(KEY_TAB)
		await _ticks(2)
		assert_bool(_screen.is_open()).is_true()
		assert_bool(_game_data.freeze).is_true()
		_press(key)
		await _ticks(2)
		assert_bool(_screen.is_open()).is_false()
		assert_bool(_game_data.freeze).is_false()
		assert_int(Game.state).is_equal(GameStateMachine.State.PLAYING)


func test_shows_magazines_and_dims_the_ones_that_do_not_fit() -> void:
	_supply().add_magazine(Magazine.create("stanag", ".223", 30, 12))
	_supply().add_bullets("9x19", 47)
	_screen.open()
	assert_str(_screen._cells[0].count_text()).is_equal("30 / 30")
	assert_float(_screen._cells[0].modulate.a).is_equal(1.0)
	assert_str(_screen._cells[3].count_text()).is_equal("12 / 30")
	assert_float(_screen._cells[3].modulate.a).is_less(1.0)
	assert_bool(_screen._cells[4].disabled).is_true()
	assert_str(_screen._bullet_counts["9x19"].text).is_equal("47")
	_screen._cells[3].pressed.emit()
	assert_bool(_screen._load_button.disabled).is_true()
	assert_bool(_screen._gun_cell._can_drop_data(Vector2.ZERO, _screen._cells[3].payload)).is_false()
	assert_bool(_screen._empty_button.disabled).is_false()


## Emptying one magazine gives the bullets to fill another; closing stops the work where it is.
func test_empties_one_fills_another_and_stops_on_close() -> void:
	_loadout.current_rig.magazines = [4, 20]
	_screen.open()
	_screen._cells[0].pressed.emit()
	assert_bool(_screen._fill_button.disabled).is_true()  # no loose bullets yet
	_screen._empty_button.pressed.emit()
	assert_bool(await _until(func() -> bool: return _supply().bullets_of(_akm.caliber) == 4)).is_true()
	await _ticks(2)
	assert_object(_screen._work).is_null()
	assert_str(_screen._cells[0].count_text()).is_equal("0 / 30")
	_screen._cells[1].pressed.emit()
	_screen._fill_button.pressed.emit()
	assert_bool(await _until(func() -> bool: return _supply().magazines[1].rounds == 21)).is_true()
	_screen.close()
	await _ticks(40)
	assert_array(_loadout.current_rig.magazines).is_equal([0, 21])
	assert_int(_supply().bullets_of(_akm.caliber)).is_equal(3)


@warning_ignore("unused_parameter")
func test_a_hit_or_the_button_stops_the_work(by_hit: bool, test_parameters := [[true], [false]]) -> void:
	_screen.open()
	_screen._cells[0].pressed.emit()
	_screen._empty_button.pressed.emit()
	assert_object(_screen._work).is_not_null()
	if by_hit:
		EventBus.damage_applied.emit(_core.get_node("Controller"), DamageInfo.new(), false)
	else:
		_screen._empty_button.pressed.emit()
	assert_object(_screen._work).is_null()
	assert_bool(_screen.is_open()).is_true()


func test_death_closes_it_and_stops_the_work() -> void:
	_screen.open()
	_screen._cells[0].pressed.emit()
	_screen._empty_button.pressed.emit()
	EventBus.player_died.emit()
	assert_bool(_screen.is_open()).is_false()
	assert_object(_screen._work).is_null()


## An AKM magazine goes into the RK-95: the chosen one, not the fullest, and the old one comes back.
func test_puts_the_chosen_magazine_into_the_gun() -> void:
	var rig: WeaponRig = _loadout.current_rig
	rig.magazines = [30]
	var chosen: Magazine = Magazine.of(_akm, 9)
	_supply().add_magazine(chosen)
	rig.slotData.amount = 3
	_screen.open()
	_screen._gun_cell._drop_data(Vector2.ZERO, _screen._cells[1].payload)
	assert_bool(_screen.is_open()).is_false()
	assert_int(rig.slotData.amount).is_equal(9)
	assert_array(rig.magazines).is_equal([30, 3])
	await _ticks(8)
	# While that clip plays, the gun takes no other magazine.
	_screen.open()
	_screen.select(_supply().magazines[0])
	assert_bool(_screen._load_button.disabled).is_true()
	_screen.close()
	Platform.release_mouse()  # headless never grants the mouse, and Game pauses when it is not granted
	assert_bool(await _until(func() -> bool: return rig.currentState == "Idle" and rig.CanLoadMagazine())).is_true()


func test_drop_throws_the_magazine_away() -> void:
	_screen.open()
	_screen._cells[0].pressed.emit()
	_screen._drop_button.pressed.emit()
	assert_array(_loadout.current_rig.magazines).is_equal([30, 30])
	assert_object(_screen.selected).is_null()
	assert_bool(_screen._drop_button.disabled).is_true()


## The widest texts: a gun with everything fitted and one that loads single rounds.
func test_fits_the_screen_with_every_slot_taken() -> void:
	for id: String in ["rk95", "remington870"]:
		var gun: Dictionary = Loadout.GUNS[id]
		_loadout.equip(id, "" if (gun["optics"] as Array).is_empty() else gun["optics"][0])
		for i: int in CarriedAmmo.SETTINGS.magazine_slots:
			_supply().add_magazine(Magazine.of(_akm, 30))
		_screen.open()
		_screen._cells[0].pressed.emit()
		await get_tree().process_frame
		var needed: Vector2 = _screen._root.get_child(1).get_combined_minimum_size()
		assert_float(needed.x).override_failure_message("%s: %s" % [id, needed]).is_less_equal(1920.0)
		assert_float(needed.y).override_failure_message("%s: %s" % [id, needed]).is_less_equal(1080.0)
		_screen.close()


## The rack gives the gun list on the use key; behind an open screen the use key does nothing.
func test_the_use_key_opens_the_rack_but_not_behind_a_screen() -> void:
	var rack: WeaponRack = auto_free((load("res://game/interaction/weapon_rack.tscn") as PackedScene).instantiate())
	add_child(rack)
	_core.get_node("Controller").set_physics_process(false)  # there is no floor here to stand on
	var camera: Camera3D = _core.get_camera()
	rack.global_transform = Transform3D(camera.global_basis, camera.global_position - camera.global_basis.z * 1.5 \
		- camera.global_basis.y * 1.0)
	var opened: Array[bool] = []
	rack.opened.connect(func() -> void: opened.append(true))
	var interactor: Interactor = auto_free(Interactor.new())
	add_child(interactor)
	interactor.setup(_core.get_node("Controller") as Controller)
	await _ticks(2)
	_screen.open()
	await _use(interactor)
	assert_array(opened).is_empty()
	_screen.close()
	await _use(interactor)
	assert_object(interactor.focus).is_not_null()
	assert_array(opened).has_size(1)


func _use(interactor: Interactor) -> void:
	for down: bool in [false, true, true, false]:
		if down:
			Input.action_press(&"interact_use")
		else:
			Input.action_release(&"interact_use")
		await _ticks(1)
		interactor.physics_update(_core.get_camera(), 1.0 / 60.0)


func _supply() -> CarriedAmmo:
	return _loadout.current_rig.supply


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _until(done: Callable, limit: int = 420) -> bool:
	for i: int in limit:
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
