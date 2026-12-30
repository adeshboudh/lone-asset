extends GdUnitTestSuite
## The Tab loadout screen: opening it must not pause the game, and it must equip what was picked.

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


func test_tab_opens_and_closes_without_the_pause_menu() -> void:
	Platform._capture_confirmed = true  # as in play: the game holds the mouse
	_press(KEY_TAB)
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


func test_equip_never_refills() -> void:
	# The same gun with another sight keeps its exact state.
	var rig: WeaponRig = _loadout.current_rig
	rig.slotData.amount = 7
	rig.slotData.condition = 60
	rig.magazines = [30, 4]
	_equip_with("ak12", "Kobra")
	rig = _loadout.current_rig
	assert_int(rig.slotData.amount).is_equal(7)
	assert_int(rig.slotData.condition).is_equal(60)
	assert_array(rig.magazines).is_equal([30, 4])
	# 42 of 121 rounds are left: about a third of the kit for any other gun, and the same back again.
	for id: String in ["mosin", "glock17", "m4a1", "ak12"]:
		_equip_with(id)
		rig = _loadout.current_rig
		assert_int(rig.TotalRounds()).is_equal(floori(42.0 / 121.0 * rig.FullKit() + 0.001))
	assert_int(rig.TotalRounds()).is_equal(42)
	# Out of ammo stays out of ammo.
	rig.SetRounds(0)
	for id: String in ["mosin", "ak12"]:
		_equip_with(id)
		assert_int(_loadout.current_rig.TotalRounds()).is_equal(0)


## The RK-95 takes the AKM's magazines: everything stays, and comes back.
func test_a_gun_with_the_same_magazines_keeps_the_ammunition() -> void:
	_equip_with("akm")
	var rig: WeaponRig = _loadout.current_rig
	rig.slotData.amount = 7
	rig.slotData.chamber = false
	rig.magazines = [30, 4, 0]
	rig.supply.add_bullets("9x19", 12)
	var supply: CarriedAmmo = rig.supply
	for id: String in ["rk95", "akm"]:
		_equip_with(id)
		rig = _loadout.current_rig
		assert_str(rig.data.magazineFamily).is_equal("ak_762")
		assert_object(rig.supply).is_same(supply)
		assert_array([rig.slotData.amount, rig.slotData.chamber]).is_equal([7, false])
		assert_array(rig.magazines).is_equal([30, 4, 0])
	assert_int(supply.bullets_of("9x19")).is_equal(12)
	# The M4A1 takes none of them, and gets the share of its kit that is left: 41 of 121.
	_equip_with("m4a1")
	assert_int(_loadout.current_rig.TotalRounds()).is_equal(41)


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
