extends "res://tests/sandbox/test_base.gd"
# HUD TEST. Loads scenes/range.tscn and checks the HUD content: the hit line after a plate hit, the
# six-line limit, Range.reset_targets() clearing every target, and the status text at start; the ammo cap is
# the tube size (maxAmount) for the manual Remington 870 and Mosin, and magazineSize for the AK-12.
# Hits are made with Target.take_hit() directly (no rig fire), so nothing here is random.
# Points to: scenes/range.tscn, scripts/range/Hud.gd, scripts/range/Range.gd, scripts/range/Target.gd.

func _initialize() -> void:
	run()

func run() -> void:
	seed(12345)
	var range_scene: Node3D = load("res://scenes/range.tscn").instantiate()
	root.add_child(range_scene)
	for i in 30:
		await physics_frame
	var hud: CanvasLayer = range_scene.get_node("Hud")
	var status: Label = hud.get_node("Status")
	var line: Label = hud.get_node("Line")
	check(status.text.contains("ammo 30/30"), "status_shows_ammo_at_start")

	var plate: Target = range_scene.get_target(100, "plate")
	plate.take_hit(40.0, plate.global_position, 99.0)
	check(line.text.contains("plate 100 m") and line.text.contains("40"), "hit_line_shows_label_and_damage")

	# Seven more hits: only the latest six lines remain.
	for i in 7:
		plate.take_hit(40.0, plate.global_position, 99.0)
	check(line.text.split("\n").size() == 6, "only_six_lines_kept")
	check(line.text.contains("(hit 8)") and not line.text.contains("(hit 2)"), "oldest_lines_dropped")

	# Reset: every target back to 0 hits and no markers left.
	var sil: Target = range_scene.get_target(25, "silhouette")
	sil.take_hit(40.0, sil.global_position, 25.0)
	range_scene.reset_targets()
	await process_frame
	await process_frame
	var clean := true
	for t in get_nodes_in_group("targets"):
		if (t as Target).hits != 0 or (t as Target).total_damage != 0.0:
			clean = false
	check(clean, "reset_zeroes_all_hits")
	check(get_nodes_in_group("hit_markers").is_empty(), "reset_clears_markers")

	# Ammo cap per gun: magazineSize for magazine guns, maxAmount (the tube) for Manual guns.
	var loadout: Loadout = range_scene.get_node("Loadout")
	loadout.equip("remington870", "")
	await process_frame
	await process_frame
	check(status.text.contains("ammo 8/8"), "status_shows_remington_tube_8_of_8")
	# Mosin: weaponAction "Manual" too (bolt, internal magazine): maxAmount 5.
	loadout.equip("mosin", "")
	await process_frame
	await process_frame
	check(status.text.contains("ammo 5/5") and status.text.contains("chamber yes"), "status_shows_mosin_5_of_5")
	loadout.equip("ak12", "")
	await process_frame
	await process_frame
	check(status.text.contains("ammo 30/30"), "status_shows_ak12_30_of_30_after_swap")

	# Reserve text: AK-12 starts with 3 spare magazines, the Remington with 60 loose rounds.
	check(status.text.contains("reserve 3"), "status_shows_ak12_reserve_3")
	loadout.equip("remington870", "")
	await process_frame
	await process_frame
	check(status.text.contains("reserve 60"), "status_shows_remington_reserve_60")
	# One round loaded into the tube (the same call Insert() makes) lowers the reserve.
	loadout.current_rig.GetAmmo(loadout.current_rig.data)
	await process_frame
	await process_frame
	check(status.text.contains("reserve 59"), "status_reserve_drops_after_insert")
	# Empty reserve is visible: 0 spare magazines for the AK-12.
	loadout.equip("ak12", "")
	loadout.current_rig.reserveMagazines = 0
	await process_frame
	await process_frame
	check(status.text.contains("reserve 0") and status.text.contains("ammo 30/30"), "status_shows_ak12_reserve_0")
	finish()
