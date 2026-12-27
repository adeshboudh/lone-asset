extends GdUnitTestSuite
## An empty gun reloads by itself, and bolt and pump guns chamber the next round without a key.

var _game_data: GameData = load("res://resources/GameData.tres")
var _rig: WeaponRig


func before_test() -> void:
	for flag: String in ["freeze", "isAiming", "isCanted", "isClearing", "isChecking", "isOccupied"]:
		_game_data.set(flag, false)


func after_test() -> void:
	Input.action_release(&"fire")
	Input.action_release(&"reload")
	Input.action_release(&"aim")
	_game_data.isAiming = false
	if is_instance_valid(_rig):
		_rig.free()
	_game_data.isInserting = false
	_game_data.isReloading = false
	_game_data.isFiring = false


func test_empty_magazine_reloads_once_by_itself() -> void:
	await _spawn("ak12")
	_rig.slotData.amount = 0  # one round left, in the chamber
	await _tap(&"fire")
	assert_bool(_rig.slotData.chamber).is_false()
	assert_bool(await _until(func() -> bool: return _rig.slotData.chamber)).is_true()
	assert_int(_rig.slotData.amount).is_equal(30)
	assert_int(_rig.reserveMagazines).is_equal(2)
	assert_bool(await _until(func() -> bool: return _rig.currentState == "Idle")).is_true()
	await _ticks(40)
	assert_int(_rig.reserveMagazines).is_equal(2)


func test_reload_keeps_partial_magazines() -> void:
	await _spawn("ak12")
	await _tap(&"reload")  # full magazine: nothing to gain
	await _ticks(20)
	assert_str(_rig.currentState).is_equal("Idle")
	assert_array(_rig.magazines).is_equal([30, 30, 30])
	_rig.slotData.amount = 12
	await _tap(&"reload")
	assert_int(_rig.slotData.amount).is_equal(30)
	assert_array(_rig.magazines).is_equal([30, 30, 12])


func test_trigger_on_an_empty_gun_clicks_once_per_pull() -> void:
	await _spawn("ak12")
	_rig.slotData.amount = 0
	_rig.reserveMagazines = 0
	_rig.slotData.chamber = false
	var event: AudioEvent = (load("res://resources/AudioLibrary.tres") as AudioLibrary).dryFireRifle
	var clicks: Array[Node] = []
	_rig.child_entered_tree.connect(func(node: Node) -> void: clicks.append(node))
	await _tap(&"fire")
	assert_int(clicks.size()).is_equal(1)
	assert_bool(event.audioClips.has((clicks[0] as AudioStreamPlayer).stream)).is_true()


func test_each_kind_of_gun_has_its_own_click_and_casing() -> void:
	var library: AudioLibrary = load("res://resources/AudioLibrary.tres")
	var expected: Dictionary = {
		"ak12": [library.dryFireRifle, library.casingRifleConcrete],
		"glock17": [library.dryFirePistol, library.casingPistolConcrete],
		"mosin": [library.dryFireBolt, library.casingRifleConcrete],
		"remington870": [library.dryFireBolt, library.shellConcrete],
	}
	for id: String in expected:
		await _spawn(id)
		assert_object(_rig.DryFireEvent()).is_same(expected[id][0])
		assert_object(_rig.HardCasingEvent()).is_same(expected[id][1])
		for event: AudioEvent in expected[id]:
			assert_int(event.audioClips.size()).is_equal(4)
		_rig.free()


func test_no_spare_magazine_does_nothing() -> void:
	await _spawn("ak12")
	_rig.slotData.amount = 0
	_rig.reserveMagazines = 0
	await _tap(&"fire")
	await _ticks(60)
	assert_bool(_rig.slotData.chamber).is_false()
	assert_str(_rig.currentState).is_equal("Idle")


@warning_ignore("unused_parameter")
func test_manual_gun_chambers_the_next_round(gun: String, test_parameters := [["mosin"], ["m28"], ["m28mod"], ["remington870"]]) -> void:
	await _spawn(gun)
	var full: int = _rig.slotData.amount
	await _tap(&"fire")
	assert_bool(_rig.slotData.chamber).is_false()
	assert_bool(await _until(func() -> bool: return _rig.slotData.chamber)).is_true()
	assert_int(_rig.slotData.amount).is_equal(full - 1)
	assert_int(_rig.reserveAmmo).is_equal(60)
	# Working the action throws the spent casing out, which is what makes its sound.
	assert_bool(await _until(func() -> bool: return not _rig.slotData.casing)).is_true()


@warning_ignore("unused_parameter")
func test_empty_manual_gun_loads_until_fire_stops_it(gun: String, test_parameters := [["mosin"], ["remington870"]]) -> void:
	await _spawn(gun)
	_rig.slotData.amount = 0
	await _tap(&"fire")
	assert_bool(await _until(func() -> bool: return _rig.slotData.amount == 2)).is_true()
	await _tap(&"fire")
	assert_bool(await _until(func() -> bool: return not _game_data.isInserting)).is_true()
	# One of the two rounds goes into the chamber: by the bolt at the end of loading, or by the pump after it.
	assert_bool(await _until(func() -> bool: return _rig.slotData.chamber)).is_true()
	assert_int(_rig.slotData.amount).is_equal(1)
	assert_int(_rig.reserveAmmo).is_equal(58)


func test_reload_key_tops_up_a_manual_gun_and_ends_when_full() -> void:
	await _spawn("mosin")
	_rig.slotData.amount = 4
	await _tap(&"reload")
	assert_bool(_game_data.isInserting).is_true()
	assert_bool(await _until(func() -> bool: return not _game_data.isInserting)).is_true()
	assert_int(_rig.slotData.amount).is_equal(5)
	assert_int(_rig.reserveAmmo).is_equal(59)


func test_rifle_lowers_while_reloading_and_aims_again() -> void:
	await _spawn("ak12")
	Input.action_press(&"aim")
	await _ticks(10)
	assert_bool(_game_data.isAiming).is_true()
	_rig.slotData.amount = 0
	await _tap(&"fire")
	assert_bool(await _until(func() -> bool: return _rig.currentState == "Reload_Empty")).is_true()
	await _ticks(10)
	assert_bool(_game_data.isReloading).is_true()
	assert_bool(_game_data.isAiming).is_false()
	assert_bool(await _until(func() -> bool: return _rig.currentState == "Idle")).is_true()
	await _ticks(3)
	assert_bool(_game_data.isReloading).is_false()
	assert_bool(_game_data.isAiming).is_true()


@warning_ignore("unused_parameter")
func test_sniper_stays_aimed_while_the_bolt_works(gun: String, test_parameters := [["mosin"], ["m28"], ["m28mod"]]) -> void:
	await _spawn(gun)
	Input.action_press(&"aim")
	await _ticks(10)
	await _tap(&"fire")
	assert_bool(await _until(func() -> bool: return _rig.currentState == "Reload")).is_true()
	while _rig.currentState == "Reload":
		assert_bool(_game_data.isAiming).is_true()
		assert_bool(_game_data.isReloading).is_false()  # the camera zooms out on this flag
		await _ticks(10)


func _spawn(gun: String) -> void:
	_rig = (load(Loadout.GUNS[gun]["scene"]) as PackedScene).instantiate() as WeaponRig
	add_child(_rig)
	await _ticks(30)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(3)
	Input.action_release(action)


func _until(done: Callable, limit: int = 420) -> bool:
	for i: int in limit:
		if done.call():
			return true
		await get_tree().physics_frame
	return done.call()


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
