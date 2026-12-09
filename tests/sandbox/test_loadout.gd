extends "res://tests/sandbox/test_base.gd"
# LOADOUT TEST. Loads scenes/range.tscn and checks Loadout.equip (optics, muzzles, lasers, rig swap,
# flag reset, frees the old rig, unsupported names, unknown gun) and the Tab menu (opens/closes, freezes
# and clears flags, no shot while open, mouse not recaptured by clicks while open, Apply button equips).
# Shooting here seeds the RNG and pins condition = 100 like tests/test_shooting.gd.
# Shooting here seeds the RNG and pins condition = 100 like tests/test_shooting.gd.
# NOTE: the headless display driver ignores MOUSE_MODE_CAPTURED (the mode reads back VISIBLE), so capture
# is only checked in a real window; here only 'not recaptured while open' (mode stays VISIBLE) is asserted.
# Points to: scenes/range.tscn, scripts/range/Loadout.gd, scripts/range/LoadoutMenu.gd.

var gd: GameData = preload("res://resources/GameData.tres")

func _initialize() -> void:
	run()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func tab_press() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_TAB
	e.physical_keycode = KEY_TAB
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	await process_frame

func run() -> void:
	seed(12345)
	var range_scene: Node3D = load("res://scenes/range.tscn").instantiate()
	root.add_child(range_scene)
	await frames(5)
	var player: PlayerCore = range_scene.get_node("Core")
	var mount: Node3D = player.get_mount()
	var loadout: Loadout = range_scene.get_node("Loadout")
	var menu: Node = range_scene.get_node("LoadoutMenu")

	# start state
	check(loadout.current_rig != null and loadout.current_rig.get_parent() == mount and mount.get_child_count() == 1, "starts_with_one_rig_in_mount")
	check(loadout.current_rig.activeOptic == null and loadout.current_rig.slotData.amount == 30, "starts_ak12_no_optic_30_rounds")
	check(Loadout.GUNS.has("ak12") and Loadout.GUNS["ak12"]["optics"] == ["ACOG", "EXPS", "HMR", "Kobra", "Leopard", "MRO", "Micro", "PRO", "Vudu"] and Loadout.GUNS["ak12"]["muzzles"] == ["PBS", "PTN"] and Loadout.GUNS["ak12"]["lasers"] == ["ANPEQ", "OZ5"], "registry_has_ak12")

	# equip_ak12_acog
	var emitted: Array = []
	loadout.equipped.connect(func(g: String, o: String, m: String, l: String) -> void: emitted.append([g, o, m, l]))
	var first_rig := loadout.current_rig
	var ok := loadout.equip("ak12", "ACOG")
	check(ok and loadout.current_rig.activeOptic != null and loadout.current_rig.activeOptic.name == "ACOG", "equip_ak12_acog")
	check(emitted == [["ak12", "ACOG", "", ""]], "equipped_signal_emitted")
	check(mount.get_child_count() == 1 and mount.get_child(0) == loadout.current_rig and loadout.current_rig != first_rig, "only_one_rig_right_after_equip")
	await process_frame
	check(not is_instance_valid(first_rig), "old_rig_freed")

	# only_one_rig_after_swap
	loadout.equip("ak12", "Kobra")
	loadout.equip("ak12", "")
	check(mount.get_child_count() == 1 and loadout.current_rig.activeOptic == null, "only_one_rig_after_swap")

	# swap_clears_flags: mid-reload, mid-aim, canted, scoped
	gd.isReloading = true
	gd.isAiming = true
	gd.isCanted = true
	gd.isInspecting = true
	gd.isChecking = true
	gd.isClearing = true
	gd.weaponPosition = 2
	var before := loadout.current_rig
	loadout.equip("ak12", "")
	check(not gd.isReloading and not gd.isAiming and not gd.isCanted and not gd.isInspecting and not gd.isChecking and not gd.isClearing and gd.weaponPosition == 1, "swap_clears_flags")
	await process_frame
	check(not is_instance_valid(before), "swap_mid_reload_frees_old_rig")

	# fire mode flag must not stay stale across gun swaps (AK on auto -> Glock reads SEMI, auto recoil profile off)
	gd.firemode = 2
	loadout.equip("glock17", "")
	check(gd.firemode == 1 and loadout.current_rig.slotData.mode == 1, "swap_resets_firemode_to_semi")
	loadout.equip("ak12", "")

	# swap with a scope equipped and aiming: isScoped true before, cleared by the swap
	loadout.equip("ak12", "ACOG")
	Input.action_press("aim")  # Handling.gd drops isAiming each tick unless the aim action is held
	await frames(30)
	check(gd.isScoped, "precondition_acog_aim_is_scoped")
	var scoped_rig := loadout.current_rig
	loadout.equip("ak12", "")
	Input.action_release("aim")
	check(not gd.isScoped and not gd.isAiming, "swap_with_scope_clears_isScoped_and_isAiming")
	await frames(10)
	check(not gd.isScoped and not gd.isAiming and not is_instance_valid(scoped_rig) and mount.get_child_count() == 1, "no_stale_scope_flags_after_frames")

	# unsupported optic / unknown gun
	var rig_before := loadout.current_rig
	emitted.clear()
	var bad := loadout.equip("ak12", "Nonexistent")
	check(not bad and loadout.current_rig.activeOptic == null and mount.get_child_count() == 1, "unsupported_optic_gives_none")
	check(emitted == [["ak12", "", "", ""]], "unsupported_optic_signal_reports_none")
	await process_frame
	var rig_mid := loadout.current_rig
	emitted.clear()
	var unknown := loadout.equip("nope", "")
	check(not unknown and loadout.current_rig == rig_mid and is_instance_valid(rig_mid) and rig_mid.is_inside_tree() and mount.get_child_count() == 1 and emitted.is_empty(), "unknown_gun_changes_nothing")

	# menu opened while the fire and aim actions are physically held (real scenario)
	loadout.equip("ak12", "ACOG")
	loadout.current_rig.slotData.condition = 100
	gd.weaponPosition = 2
	await frames(12)
	Input.action_press("aim")
	await frames(30)
	check(gd.isAiming and gd.isScoped, "precondition_held_aim_scoped")
	Input.action_press("fire")
	await frames(2)
	menu.open()
	var held_ammo: int = loadout.current_rig.slotData.amount
	await frames(15)
	check(not gd.isAiming and not gd.isFiring and not gd.isScoped and gd.freeze, "menu_open_with_held_aim_and_fire_clears_flags")
	check(loadout.current_rig.slotData.amount == held_ammo, "menu_open_with_held_fire_no_shot")
	Input.action_release("fire")
	Input.action_release("aim")
	await frames(5)
	menu.close()
	await frames(3)
	loadout.equip("ak12", "")

	# freeze is restored, not forced to false
	gd.freeze = true
	menu.open()
	menu.close()
	check(gd.freeze, "menu_opened_while_frozen_stays_frozen_after_close")
	menu.open()
	menu.open()
	menu.close()
	check(gd.freeze, "double_open_then_close_restores_original_frozen")
	gd.freeze = false
	menu.open()
	menu.open()
	menu.close()
	check(not gd.freeze, "double_open_then_close_restores_original_unfrozen")

	# menu opens via the Tab key, freezes, clears flags, shows the mouse
	gd.isFiring = true
	gd.isAiming = true
	await tab_press()
	check(menu.is_open() and gd.freeze and not gd.isFiring and not gd.isAiming, "tab_opens_menu_freezes_and_clears_flags")

	# menu_blocks_fire (even from the high stance, with the rig's own fire rule satisfied)
	loadout.current_rig.slotData.condition = 100
	gd.weaponPosition = 2
	var ammo: int = loadout.current_rig.slotData.amount
	Input.action_press("fire")
	await frames(10)
	Input.action_release("fire")
	await frames(3)
	check(loadout.current_rig.slotData.amount == ammo and not gd.isFiring, "menu_blocks_fire")

	# a click while the menu is open must not recapture the mouse
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(60, 400)
	Input.parse_input_event(click)
	await process_frame
	await process_frame
	check(range_scene.recapture_count == 0 and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "click_does_not_recapture_while_menu_open")
	var release := click.duplicate() as InputEventMouseButton
	release.pressed = false
	Input.parse_input_event(release)  # the click is also the "fire" action; release it
	await process_frame

	# menu content: the gun list plus the selected gun's optics, muzzles and lasers, each with "none" first
	var guns: ItemList = menu.find_child("Guns", true, false)
	var optics: OptionButton = menu.find_child("Optics", true, false)
	var muzzles: OptionButton = menu.find_child("Muzzles", true, false)
	var lasers: OptionButton = menu.find_child("Lasers", true, false)
	var apply: Button = menu.find_child("Apply", true, false)
	check(guns != null and guns.item_count == Loadout.GUNS.size() and guns.get_item_text(0) == "AK-12", "menu_lists_guns")
	var want_optics: Array = Loadout.GUNS["ak12"]["optics"]
	check(optics != null and optics.item_count == want_optics.size() + 1 and optics.get_item_text(0) == "none" and optics.get_item_text(1) == want_optics[0] and optics.get_item_text(optics.item_count - 1) == want_optics[want_optics.size() - 1], "menu_lists_optics_plus_none")
	var want_muzzles: Array = Loadout.GUNS["ak12"]["muzzles"]
	check(muzzles != null and muzzles.item_count == want_muzzles.size() + 1 and muzzles.get_item_text(0) == "none", "menu_lists_muzzles_plus_none")
	var want_lasers: Array = Loadout.GUNS["ak12"]["lasers"]
	check(lasers != null and lasers.item_count == want_lasers.size() + 1 and lasers.get_item_text(0) == "none", "menu_lists_lasers_plus_none")

	# Apply equips the selection and closes the menu
	guns.select(0)
	guns.item_selected.emit(0)
	optics.select(optics.get_item_count() - 1)  # last optic in the list
	var want_optic := optics.get_item_text(optics.selected)
	apply.pressed.emit()
	check(loadout.current_rig.activeOptic != null and loadout.current_rig.activeOptic.name == want_optic, "apply_equips_selected_optic")
	check(not menu.is_open() and not gd.freeze, "menu_close_restores")

	# once closed, a click does reach Range's recapture (seam: recapture_count)
	Input.parse_input_event(click)
	await process_frame
	await process_frame
	check(range_scene.recapture_count == 1, "click_recaptures_when_menu_closed")
	Input.parse_input_event(release)
	await process_frame

	# Tab again toggles it closed; the gun fires after closing
	await tab_press()
	check(menu.is_open(), "tab_opens_again")
	await tab_press()
	check(not menu.is_open() and not gd.freeze, "tab_closes_again")
	loadout.current_rig.slotData.condition = 100
	gd.weaponPosition = 2
	ammo = loadout.current_rig.slotData.amount
	await frames(12)
	Input.action_press("fire")
	await frames(2)
	Input.action_release("fire")
	await frames(3)
	check(loadout.current_rig.slotData.amount == ammo - 1, "fires_after_menu_closed")
	finish()
