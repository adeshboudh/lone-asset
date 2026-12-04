extends "res://tests/sandbox/test_base.gd"
# RANGE TEST. Loads scenes/range.tscn and checks the six target stations, the player spawn and the distance signs.
# Points to: scenes/range.tscn, scripts/range/Range.gd, scripts/range/Hud.gd.

var gd: GameData = preload("res://resources/GameData.tres")

func _initialize() -> void:
	run()

# Wait n physics ticks.
func frames(n: int) -> void:
	for i in n:
		await physics_frame

# Press an action for two ticks, then give the player time to settle.
func tap(action: String) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(30)

func run() -> void:
	var range_scene: Node3D = load("res://scenes/range.tscn").instantiate()
	root.add_child(range_scene)
	for i in 30:
		await physics_frame

	var stations: Array[Node3D] = range_scene.get_stations()
	check(stations.size() == 6, "range_has_six_stations")

	var ok := stations.size() == 6
	if ok:
		for i in 6:
			var d: int = range_scene.DISTANCES[i]
			if absf(stations[i].global_position.z + d) > 0.01:
				ok = false
	check(ok, "stations_at_expected_distances")

	var plate: Target = range_scene.get_target(100, "plate")
	var sil: Target = range_scene.get_target(100, "silhouette")
	check(plate != null and sil != null and absf(plate.global_position.x + 1.5) < 0.01 and absf(sil.global_position.x - 1.5) < 0.01 and absf(plate.global_position.z + 100) < 0.01,
		"targets_on_expected_sides")
	check(plate != null and plate.is_in_group("targets") and plate.distance == 100 and plate.kind == "plate" and plate.collision_layer == 4,
		"target_has_kind_and_distance")

	check(range_scene.get_target(75, "plate") == null and range_scene.get_target(100, "bogus") == null, "get_target_unknown_is_null")
	var all_ok := true
	for d: int in range_scene.DISTANCES:
		for k in ["plate", "silhouette"]:
			var tt: Target = range_scene.get_target(d, k)
			if tt == null or tt.distance != d or tt.kind != k:
				all_ok = false
	check(all_ok, "all_twelve_targets_are_real_targets")
	if plate != null:
		plate.take_hit(30.0, plate.global_position, 100.0)
	check(plate != null and plate.hits == 1, "station_target_accepts_hit")

	var core: PlayerCore = range_scene.get_node("Core")
	var player: Controller = core.controller
	check(absf(player.global_position.y) < 0.1 and gd.isGrounded, "player_spawns_on_ground")
	check(core.get_mount().get_child_count() == 1 and core.get_mount().get_child(0) is WeaponRig and core.get_mount().get_child(0) == range_scene.get_node("Loadout").current_rig, "rig_in_mount")

	var signs := 0
	var signs_ok := true
	for n in range_scene.find_children("*", "Label3D", true, false):
		signs += 1
		var d := int(round(-n.position.z))
		if n.text != "%d m" % d or d % 25 != 0 or absf(n.position.x) != 5.0:
			signs_ok = false
	check(signs == 8, "distance_signs_exist")
	check(signs_ok, "signs_have_matching_text_z_and_sit_at_x_5")

	# Crouching on the real ground: Controller.gd refuses while its Above ray, which starts at the feet,
	# touches anything, so the ray must not catch the floor. Checked at the start, after walking and after a jump.
	await tap("crouch")
	check(gd.isCrouching, "can_crouch_at_spawn")
	await tap("crouch")
	check(not gd.isCrouching, "can_stand_again")
	Input.action_press("forward")
	await frames(90)
	Input.action_release("forward")
	await frames(90)
	await tap("crouch")
	check(gd.isCrouching, "can_crouch_after_walking")
	await tap("crouch")
	await tap("jump")
	await frames(60)
	await tap("crouch")
	check(gd.isCrouching, "can_crouch_after_jumping")
	await tap("crouch")
	core.respawn()
	await frames(60)
	await tap("crouch")
	check(gd.isCrouching, "can_crouch_after_respawn")
	await tap("crouch")

	var hud: CanvasLayer = range_scene.get_node("Hud")
	hud.show_line("hello")
	hud.set_status("status")
	check(hud is CanvasLayer, "hud_is_canvaslayer")
	finish()
