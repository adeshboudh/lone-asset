extends GdUnitTestSuite
## The gun list of the weapon rack: opening it must not pause the game, and it must equip what was picked.

var _game_data: GameData = load("res://resources/GameData.tres")
var _core: PlayerCore
var _loadout: Loadout
var _menu: LoadoutMenu
var _previous_state: GameStateMachine.State


func before_test() -> void:
	_previous_state = Game._machine.state
	_core = auto_free((load("res://scenes/core.tscn") as PackedScene).instantiate())
	add_child(_core)
	_loadout = auto_free(Loadout.new())
	_loadout.player = _core
	add_child(_loadout)
	_menu = auto_free((load("res://scenes/loadout_menu.tscn") as PackedScene).instantiate())
	_menu.loadout = _loadout
	add_child(_menu)
	await _frames(2)
	Game._machine.state = GameStateMachine.State.PLAYING


func after_test() -> void:
	get_tree().paused = false
	Game._pause_menu.close()
	Game._machine.state = _previous_state
	Platform.release_mouse()
	_game_data.freeze = false


func test_opens_at_the_rack_and_tab_closes_it_without_the_pause_menu() -> void:
	_press(KEY_TAB)
	assert_bool(_menu.is_open()).is_false()  # Tab is the inventory's
	Platform._capture_confirmed = true  # as in play: the game holds the mouse
	_menu.open()
	await _frames(3)
	assert_bool(_menu.is_open()).is_true()
	assert_bool(_game_data.freeze).is_true()
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)
	assert_int(Game.state).is_equal(GameStateMachine.State.PLAYING)
	assert_bool(Game._pause_menu.visible).is_false()
	_press(KEY_TAB)
	await _frames(1)
	assert_bool(_menu.is_open()).is_false()
	assert_bool(_game_data.freeze).is_false()
	assert_bool(Platform.is_capture_pending() or Platform.is_mouse_captured()).is_true()


func test_escape_closes_the_screen_and_does_not_pause() -> void:
	_menu.open()
	_press(KEY_ESCAPE)
	await _frames(1)
	assert_bool(_menu.is_open()).is_false()
	assert_int(Game.state).is_equal(GameStateMachine.State.PLAYING)


func test_death_closes_the_screen_and_leaves_the_mouse_free() -> void:
	_menu.open()
	EventBus.player_died.emit()
	assert_bool(_menu.is_open()).is_false()
	assert_bool(Platform.is_capture_pending()).is_false()
	assert_int(Input.mouse_mode).is_equal(Input.MOUSE_MODE_VISIBLE)


func test_equips_the_picked_gun_and_reopens_on_it() -> void:
	_menu.open()
	assert_str(_menu.selected_gun).is_equal("ak12")
	(_menu._gun_cells["m4a1"] as LoadoutCell).pressed.emit()
	_menu.toggle_part("optic", "Kobra")
	var slot: LoadoutCell = _menu._slot_cells["muzzle"]
	assert_bool(slot._can_drop_data(Vector2.ZERO, {"slot": "optic", "part": "ACOG"})).is_false()
	assert_bool(slot._can_drop_data(Vector2.ZERO, {"slot": "muzzle", "part": "SOCOM"})).is_true()
	slot._drop_data(Vector2.ZERO, {"slot": "muzzle", "part": "SOCOM"})
	_menu._equip_button.pressed.emit()
	assert_bool(_menu.is_open()).is_false()
	assert_str(_loadout.current_gun).is_equal("m4a1")
	assert_str(_loadout.current_optic).is_equal("Kobra")
	assert_str(_loadout.current_muzzle).is_equal("SOCOM")
	_menu.select_gun("glock17")
	_menu.open()
	assert_str(_menu.selected_gun).is_equal("m4a1")
	assert_str(_menu.selection["optic"]).is_equal("Kobra")


func test_the_rack_hands_out_a_full_kit_and_replaces_the_old_one() -> void:
	var rig: WeaponRig = _loadout.current_rig
	rig.slotData.amount = 7
	rig.magazines = [4, 0]
	rig.supply.add_bullets("9x19", 12)
	for id: String in ["akm", "mosin", "ak12"]:
		_equip_with(id)
		rig = _loadout.current_rig
		assert_bool(rig.slotData.chamber).is_true()
		assert_int(rig.slotData.amount).is_equal(rig.Capacity())
		assert_array(rig.supply.magazines.map(func(magazine: Magazine) -> int: return magazine.rounds)) \
			.is_equal([] if rig.IsManual() else [30, 30, 30])
		assert_dict(rig.supply.bullets.duplicate()).is_equal({rig.data.caliber: 60} if rig.IsManual() else {})


func _equip_with(id: String, optic: String = "") -> void:
	_menu.open()
	_menu.selection = {"optic": optic, "muzzle": "", "laser": ""}
	_menu.select_gun(id)
	_menu.equip_selected()


## Every gun and attachment has a picture, and the fullest gun fits 1920x1080 inside the 67 px margin.
func test_every_gun_has_pictures_and_fits_the_screen() -> void:
	_menu.open()
	for id: String in Loadout.GUNS:
		_menu.select_gun(id)
		await _frames(1)
		assert_object(_menu._picture.texture).override_failure_message(id).is_not_null()
		for slot: String in LoadoutScreenRules.SLOTS:
			for cell: Node in (_menu._part_grids[slot] as GridContainer).get_children():
				assert_object((cell as LoadoutCell)._picture.texture) \
					.override_failure_message("%s %s" % [id, (cell as LoadoutCell).caption()]).is_not_null()
		var needed: Vector2 = _menu._root.get_child(1).get_combined_minimum_size()
		assert_float(needed.x).override_failure_message("%s: %s" % [id, needed]).is_less_equal(1920.0)
		assert_float(needed.y).override_failure_message("%s: %s" % [id, needed]).is_less_equal(1080.0)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame
