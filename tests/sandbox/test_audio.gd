extends "res://tests/sandbox/test_base.gd"
# GUN SOUND TEST. Loads scenes/range.tscn, equips each gun through Loadout.equip() and checks that the original
# game's gun sounds play at the original moments (scripts/rig/WeaponRig.gd, the Play* functions):
#   * every gun: shot (fireSemi and tailOutdoor) and ammo check,
#   * AK-12 and Glock 17: casing drop after a shot, and the four magazine reload cases,
#   * Mosin and Remington 870 (manual): pump/bolt reload with its casing drop (a clip event), and the three
#     shell-loading sounds,
#   * AK-12 only: fire selector, a shot in auto (fireAuto), inspect, jam and jam clearing, optic rail,
#   * a gun swapped right after a shot (the casing drop is still waiting) and a sound that was never imported.
# A reload case is set up on a freshly equipped gun (so the suite does not sit through every reload clip), with
# reserveMagazines set because the cases need more magazines than the rig starts with.
# Play on the range cannot reach the two cases without a magazine or the jam, so the suite sets them up by hand
# (it hides the magazine, and sets condition = 0 for the jam).
# Same determinism rules as tests/test_shooting.gd: seeded RNG, slotData.condition = 100, high stance.
# Points to: scenes/range.tscn, scripts/range/Loadout.gd, scripts/rig/WeaponRig.gd, scripts/audio/
# AudioInstance2D.gd, resources/AudioLibrary.tres, the gun stats files weapons/<id>/*.tres (their sound fields
# are written by `make add-audio GUN=...`).

var gd: GameData = preload("res://resources/GameData.tres")
var lib: AudioLibrary = load("res://resources/AudioLibrary.tres")
var loadout: Loadout
var rig: WeaponRig

func _initialize() -> void:
	timeout_sec = 100.0  # the suite plays through reload and insert clips: far more than half the default 60 s
	listen()
	run()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

# Press an action for one physics tick (what WeaponRig._physics_process reads).
func tap(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	Input.action_release(action)

# Press an action for one rendered frame (WeaponRig.Firemode() is polled in _process).
func tap_frame(action: String) -> void:
	await process_frame
	Input.action_press(action)
	await process_frame
	Input.action_release(action)

# Send an input event and its release: WeaponRig._input only runs when an event arrives.
func send(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await frames(3)
	var release: InputEvent = event.duplicate()
	release.set("pressed", false)
	Input.parse_input_event(release)
	await frames(3)

func send_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	await send(event)

func send_wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	await send(event)

# wait_state(): wait (max `limit` physics frames) until the state machine is in `state`. True if reached.
func wait_state(state: String, limit := 600) -> bool:
	for i in limit:
		if rig.currentState == state:
			return true
		await physics_frame
	return rig.currentState == state

# heard_within(): wait (max `limit` physics frames, 60 = 1 s) until one of the event's clips has been heard.
func heard_within(event: AudioEvent, limit: int) -> bool:
	for i in limit:
		if played(event):
			return true
		await physics_frame
	return played(event)

# equip(): a fresh rig, settled in Idle.
func equip(gun_id: String, optic := "") -> void:
	loadout.equip(gun_id, optic)
	rig = loadout.current_rig
	await frames(30)

# shoot(): press "fire" from the high stance. Returns before the rig has processed the press: wait at least one
# more physics frame before checking what the shot did, or before taking the rig away.
func shoot() -> void:
	rig.slotData.condition = 100
	gd.weaponPosition = 2
	await tap("fire")

# settle(): the shot is over and the state machine is back in Idle.
func settle() -> void:
	await frames(15)
	await wait_state("Idle")
	await frames(2)

func run() -> void:
	var range_scene: Node3D = load("res://scenes/range.tscn").instantiate()
	root.add_child(range_scene)
	await frames(30)
	seed(4040)
	loadout = range_scene.get_node("Loadout")

	for gun: String in ["ak12", "glock17", "mosin", "remington870"]:
		await shot_and_ammo_check(gun)
	for gun: String in ["ak12", "glock17"]:
		await magazine_gun(gun)
	await manual_gun("mosin", lib.casingSoft)
	await manual_gun("remington870", lib.shellSoft)
	await rifle_handling()
	await switch_after_shot()
	await missing_gun_sound_is_silent()
	finish()

func shot_and_ammo_check(gun: String) -> void:
	await equip(gun)
	var d: WeaponData = rig.data
	check(d.fireSemi != null and d.tailOutdoor != null and d.ammoCheck != null, gun + "_stats_name_sounds")
	heard.clear()
	await shoot()
	await frames(3)
	check(played(d.fireSemi), gun + "_fire_sound")
	check(played(d.tailOutdoor), gun + "_tail_sound")
	await settle()
	heard.clear()
	await tap("ammo_check")
	await frames(3)
	check(played(d.ammoCheck), gun + "_ammo_check_sound")

# magazine_reload(): one of the four magazine cases on a fresh gun: R plays `field` and no other reload sound.
func magazine_reload(gun: String, magazine_in: bool, chambered: bool, field: String) -> void:
	await equip(gun)
	var d: WeaponData = rig.data
	rig.reserveMagazines = 3
	rig.magazine.visible = magazine_in
	rig.slotData.chamber = chambered
	heard.clear()
	await tap("reload")
	await frames(12)  # past the 0.1 s pulse of the animator condition
	var only := true
	for other: String in ["reloadEmpty", "reloadTactical", "magazineAttachEmpty", "magazineAttachTactical"]:
		if other != field and played(d.get(other)):
			only = false
	check(played(d.get(field)) and only, "%s_reload_sound_%s" % [gun, field])

func magazine_gun(gun: String) -> void:
	await equip(gun)
	heard.clear()
	await shoot()
	check(await heard_within(lib.casingSoft, 60), gun + "_casing_drop_after_shot")
	await magazine_reload(gun, true, true, "reloadTactical")
	await magazine_reload(gun, true, false, "reloadEmpty")
	await magazine_reload(gun, false, true, "magazineAttachTactical")
	await magazine_reload(gun, false, false, "magazineAttachEmpty")

func manual_gun(gun: String, casing: AudioEvent) -> void:
	await equip(gun)
	var d: WeaponData = rig.data
	heard.clear()
	await shoot()
	await frames(60)
	check(played(d.fireSemi) and not played(casing), gun + "_shot_ejects_nothing")
	await settle()
	heard.clear()
	await tap("reload")
	await frames(3)
	check(played(d.reload), gun + "_reload_sound")
	check(await heard_within(casing, 120), gun + "_casing_drop_on_reload")
	await settle()

	heard.clear()
	await tap("prepare")
	await frames(3)
	check(played(d.insertStart), gun + "_insert_start_sound")
	await wait_state("Insert_Idle")
	heard.clear()
	await tap("insert")
	await frames(3)
	check(played(d.insert), gun + "_insert_sound")
	await wait_state("Insert", 30)
	await wait_state("Insert_Idle")
	heard.clear()
	await tap("prepare")
	await frames(3)
	check(played(d.insertEnd), gun + "_insert_end_sound")
	await wait_state("Idle")

# rifle_handling(): the shared handling sounds (AudioLibrary), on the AK-12 with the Kobra sight.
func rifle_handling() -> void:
	await equip("ak12", "Kobra")

	heard.clear()
	await tap_frame("firemode")
	await frames(3)
	check(played(lib.auto) and not played(lib.semi) and rig.slotData.mode == 2, "firemode_auto_sound")
	# in auto the shot plays the gun's other fire sound
	heard.clear()
	await shoot()
	await frames(3)
	check(played(rig.data.fireAuto) and not played(rig.data.fireSemi), "ak12_auto_fire_sound")
	await settle()
	heard.clear()
	await tap_frame("firemode")
	await frames(3)
	check(played(lib.semi) and not played(lib.auto) and rig.slotData.mode == 1, "firemode_semi_sound")

	heard.clear()
	await send_action("inspect")
	check(played(lib.inspectStart), "inspect_start_sound")
	await frames(60)
	heard.clear()
	await send_action("weapon_high")
	check(played(lib.inspectRotate), "inspect_rotate_sound")
	await frames(60)
	heard.clear()
	await send_action("weapon_low")
	check(played(lib.inspectRotate), "inspect_rotate_back_sound")
	await frames(60)
	heard.clear()
	await send_action("inspect")
	check(played(lib.inspectEnd) and not gd.isInspecting, "inspect_end_sound")
	await settle()

	var z: float = rig.activeOptic.position.z
	for button: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		heard.clear()
		Input.action_press("rail_movement")
		await send_wheel(button)
		Input.action_release("rail_movement")
		var moved: float = rig.activeOptic.position.z - z
		z = rig.activeOptic.position.z
		var way := "up" if button == MOUSE_BUTTON_WHEEL_UP else "down"
		check(played(lib.UIClick) and absf(moved) > 0.005, "rail_move_%s_sound" % way)

	rig.slotData.condition = 0
	gd.weaponPosition = 2
	heard.clear()
	await tap("fire")
	await frames(3)
	check(rig.slotData.state == "Jammed" and played(lib.malfunction) and not played(rig.data.fireSemi), "jam_sound")
	await settle()
	heard.clear()
	await tap("reload")
	await frames(3)
	check(played(lib.malfunctionClearRifle), "jam_clear_sound")
	await frames(150)  # clearing takes 2 s
	check(rig.slotData.state == "" and not gd.isClearing, "jam_cleared")

# A gun swapped while its casing drop is still waiting must not raise a script error (run_all.sh fails on one).
func switch_after_shot() -> void:
	await equip("ak12")
	var old := rig
	var rounds: int = old.slotData.amount
	heard.clear()
	await shoot()
	await physics_frame  # the rig processes the shot
	check(old.slotData.amount == rounds - 1 and played(old.data.fireSemi) and not played(lib.casingSoft),
		"switch_after_shot_fired_casing_pending")
	loadout.equip("glock17", "")
	rig = loadout.current_rig
	await frames(60)
	check(not is_instance_valid(old) and is_instance_valid(rig) and rig.data.file == "Glock_17", "switch_after_shot")

func missing_gun_sound_is_silent() -> void:
	await equip("ak12")
	var fire: AudioEvent = rig.data.fireSemi
	rig.data = rig.data.duplicate()
	rig.data.fireSemi = null
	var rounds: int = rig.slotData.amount
	heard.clear()
	await shoot()
	await frames(3)
	check(rig.slotData.amount == rounds - 1 and played(rig.data.tailOutdoor) and not played(fire),
		"missing_gun_sound_is_silent")
