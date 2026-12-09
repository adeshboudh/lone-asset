extends "res://tests/sandbox/test_base.gd"
# ATTACHMENTS TEST. For every gun and every listed attachment (Loadout.GUNS optics/muzzles/lasers):
# fit it, assert the node is visible, assert every mesh surface under it has a material, fire once.
# For muzzles with a suppressed event, assert the quiet shot (d.fireSuppressed) is what plays.
# Points to: scripts/range/Loadout.gd (GUNS, equip), scripts/rig/WeaponRig.gd, attachments/<id>/.

var gd: GameData = preload("res://resources/GameData.tres")
var loadout: Loadout

func _initialize() -> void:
	timeout_sec = 115.0  # up to ~16 attachments on the busiest gun; fits are instant, one shot each
	run()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func tap(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)

# Laser.gd and the zoom/secondary branches read raw key events in _input, which action_press
# never dispatches, so send a real key press. Input events flush on process frames in headless runs.
func key_tap(keycode: Key) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	await process_frame
	var up := InputEventKey.new()
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame

func untextured(node: Node) -> Array[String]:
	var bare: Array[String] = []
	for m in [node] + node.find_children("*", "MeshInstance3D", true, false):
		if not (m is MeshInstance3D):
			continue
		var mesh: MeshInstance3D = m
		if mesh.mesh == null:
			bare.append("%s:null-mesh" % mesh.name)
			continue
		for i in mesh.mesh.get_surface_count():
			var material: Material = mesh.material_override
			if material == null:
				material = mesh.get_surface_override_material(i)
			if material == null:
				bare.append("%s:%d" % [mesh.name, i])
	return bare

func run() -> void:
	listen()
	var range_scene: Node3D = load("res://scenes/range.tscn").instantiate()
	root.add_child(range_scene)
	await frames(5)
	loadout = range_scene.get_node("Loadout")

	for id: String in Loadout.GUNS:
		var entry: Dictionary = Loadout.GUNS[id]
		var slots: Array = []
		for o in entry["optics"]:
			slots.append(["optic", String(o)])
		for m in entry["muzzles"]:
			slots.append(["muzzle", String(m)])
		for l in entry["lasers"]:
			slots.append(["laser", String(l)])
		if slots.is_empty():
			continue
		for slot in slots:
			var kind: String = slot[0]
			var name: String = slot[1]
			var optic := name if kind == "optic" else ""
			var muzzle := name if kind == "muzzle" else ""
			var laser := name if kind == "laser" else ""
			var ok := loadout.equip(id, optic, muzzle, laser)
			var rig := loadout.current_rig
			check(ok and rig != null and rig.attachments.has_node(name), "%s_%s_fits" % [id, name])
			if rig == null or not rig.attachments.has_node(name):
				continue
			var node: Node = rig.attachments.get_node(name)
			check(node.visible, "%s_%s_visible" % [id, name])
			# Risers (Micro/MRO mounts) hang under their sight with no visible flag in the
			# original, so they show with it; a hidden one leaves the sight floating.
			var risers_hidden: Array[String] = []
			for r in node.find_children("*", "Node3D", true, false):
				if String((r as Node).name).begins_with("Micro_Mount") or String((r as Node).name).begins_with("MRO_Mount"):
					if not (r as Node3D).visible:
						risers_hidden.append(String((r as Node).name))
			check(risers_hidden.is_empty(), "%s_%s_risers %s" % [id, name, risers_hidden])
			var bare := untextured(node)
			check(bare.is_empty(), "%s_%s_materials %s" % [id, name, bare])
			# One shot: seed the stance and condition so the trigger always answers.
			rig.slotData.condition = 100
			gd.weaponPosition = 2
			await frames(3)
			var d: Resource = rig.data
			var rounds: int = rig.slotData.amount
			var chambered: bool = rig.slotData.chamber
			heard.clear()
			await tap("fire")
			await frames(6)
			check(chambered and (rig.slotData.amount < rounds or not rig.slotData.chamber), "%s_%s_fires" % [id, name])
			if kind == "muzzle" and d.fireSuppressed != null:
				check(played(d.fireSuppressed), "%s_%s_suppressed_heard" % [id, name])
			await frames(6)

	# Laser toggle: T switches the beam on the fitted ANPEQ off and on with a gadget click.
	loadout.equip("ak12", "", "", "ANPEQ")
	var rig := loadout.current_rig
	var beam: MeshInstance3D = rig.attachments.get_node("ANPEQ/Laser/Beam")
	check(beam != null and not beam.is_visible_in_tree(), "laser_starts_hidden")
	await key_tap(KEY_T)
	await frames(2)
	check(beam.is_visible_in_tree(), "laser_toggle_shows_beam")
	await key_tap(KEY_T)
	await frames(2)
	check(not beam.is_visible_in_tree(), "laser_toggle_hides_beam")
	finish()
