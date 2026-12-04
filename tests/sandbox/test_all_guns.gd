extends "res://tests/sandbox/test_base.gd"
# ALL GUNS TEST. Equips every weapon of the original game on the range and checks what a player would notice:
# the gun is in the loadout list, every gun mesh has a material with a picture, the parts the original hides are
# hidden, each listed optic fits, a shot uses a round and is heard, and R plays the matching reload sound.
# Points to: scenes/range.tscn, scripts/range/Loadout.gd (GUNS), scripts/rig/WeaponRig.gd, weapons/<id>/.

# One id per stats file below the original's Items/Weapons/ (29), by the tools' id rule.
const EXPECTED := ["ak12", "akm", "aks74u", "colt1911", "glock17", "hk416", "hpda", "jatimatic", "kar21223",
	"kar21308", "kp31", "m28", "m28mod", "m4a1", "m78", "makarov", "mk18", "mosin", "mp5", "mp5k", "mp5sd",
	"mp7", "p320", "remington870", "rk62", "rk62m", "rk95", "svd", "vss"]

var gd: GameData = preload("res://resources/GameData.tres")
var loadout: Loadout

func _initialize() -> void:
	timeout_sec = 110.0  # 29 guns; stays under the 120 s limit of tests/run_all.sh
	run()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func tap(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)

# wait_idle(): wait until the rig's state machine reports "Idle". True if it got there.
func wait_idle(rig: WeaponRig) -> bool:
	for i in 240:
		await physics_frame
		if rig.currentState == "Idle":
			return true
	return false

# A material that will not render as a blank surface: the game's shader with an albedo texture, or one of the
# plain stand-ins tools/make_rig.py writes.
func has_picture(material: Material) -> bool:
	if material is ShaderMaterial:
		return material.get_shader_parameter("albedo") != null
	return material is StandardMaterial3D

# bare_surfaces(): "mesh:surface" for every visible gun surface without such a material.
func bare_surfaces(rig: WeaponRig) -> Array[String]:
	var bare: Array[String] = []
	for mesh in rig.skeleton.get_children():
		if not (mesh is MeshInstance3D) or not mesh.visible:
			continue
		for i in mesh.mesh.get_surface_count():
			var material: Material = mesh.material_override
			if material == null:
				material = mesh.get_surface_override_material(i)
			if not has_picture(material):
				bare.append("%s:%d" % [mesh.name, i])
	return bare

func run() -> void:
	listen()
	var range_scene: Node3D = load("res://scenes/range.tscn").instantiate()
	root.add_child(range_scene)
	await frames(5)
	loadout = range_scene.get_node("Loadout")

	var registered: Array = Loadout.GUNS.keys()
	registered.sort()
	var wanted: Array = EXPECTED.duplicate()
	wanted.sort()
	check(registered == wanted, "loadout_lists_every_gun (missing %s)" % [wanted.filter(func(id): return not registered.has(id))])

	for id: String in EXPECTED:
		if not Loadout.GUNS.has(id):
			check(false, "%s_registered" % id)
			continue
		for optic: String in Loadout.GUNS[id]["optics"]:
			check(loadout.equip(id, optic) and loadout.current_rig.activeOptic != null, "%s_optic_%s" % [id, optic])
		loadout.equip(id, "")
		var rig := loadout.current_rig
		var d: Resource = rig.data
		var bare := bare_surfaces(rig)
		check(bare.is_empty(), "%s_textured %s" % [id, bare])
		check(d.fireSemi != null and d.tailOutdoor != null and d.ammoCheck != null, "%s_has_sounds" % id)
		if not await wait_idle(rig):
			check(false, "%s_reaches_idle (state %s)" % [id, rig.currentState])
			continue

		rig.slotData.condition = 100
		gd.weaponPosition = 2
		var rounds: int = rig.slotData.amount
		var chambered: bool = rig.slotData.chamber
		heard.clear()
		await tap("fire")
		await frames(6)
		check(chambered and (rig.slotData.amount < rounds or not rig.slotData.chamber), "%s_fires" % id)
		check(played(d.fireSemi), "%s_shot_heard" % id)

		await frames(30)
		heard.clear()
		var manual: bool = d.weaponAction == "Manual"
		var expected: AudioEvent = d.reload if manual else d.reloadTactical
		await tap("reload")
		await frames(10)
		check(expected != null and played(expected), "%s_reload_heard" % id)

	# KAR-21 is one model holding both calibres: each variant hides the other's parts.
	for pair: Array in [["kar21223", "308"], ["kar21308", "223"]]:
		if Loadout.GUNS.has(pair[0]):
			loadout.equip(pair[0], "")
			var shown: Array = loadout.current_rig.skeleton.get_children().filter(
				func(m): return m is MeshInstance3D and m.visible and String(m.name).contains(pair[1]))
			check(shown.is_empty(), "%s_hides_%s_parts %s" % [pair[0], pair[1], shown.map(func(m): return m.name)])
	finish()
