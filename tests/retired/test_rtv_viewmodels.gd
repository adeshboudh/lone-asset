extends GdUnitTestSuite
## The RTV imported arsenal: every data/weapons/rtv_*.tres loads, its viewmodel
## (content/weapons/rtv/guns/<id>/) instantiates with a Muzzle, armed hands,
## ported materials and slide data, its clips exist and fit the reload times,
## and every sound it names is in the bank (with a muffled copy for walls).
## Attachments (content/weapons/rtv/attachments/<name>/) load with their meshes
## and materials.

const GUNS_DIR := "res://content/weapons/rtv/guns"
const DEFINITIONS_DIR := "res://data/weapons"
const BANK: SoundBank = preload("res://data/audio/sound_bank.tres")


func _rtv_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	var dir := DirAccess.open(DEFINITIONS_DIR)
	for file in dir.get_files():
		if file.begins_with("rtv_") and file.ends_with(".tres") and not file.ends_with("_suppressed.tres"):
			ids.append(StringName(file.get_basename()))
	ids.sort()
	return ids


func _attachment_ids() -> Array[String]:
	var ids: Array[String] = []
	var dir := DirAccess.open("res://content/weapons/rtv/attachments")
	for sub in dir.get_directories():
		if sub == "common":
			continue
		if ResourceLoader.exists("res://content/weapons/rtv/attachments/%s/attachment.tres" % sub):
			ids.append(sub)
	return ids


func test_every_rtv_definition_loads_with_sane_numbers() -> void:
	var ids := _rtv_ids()
	assert_int(ids.size()).is_equal(29)
	for wid in ids:
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		assert_object(definition).override_failure_message("missing %s" % wid).is_not_null()
		assert_float(definition.damage).override_failure_message("%s damage" % wid).is_greater(0.0)
		assert_float(definition.fire_rate_rpm).is_between(30, 1000)
		assert_float(definition.muzzle_velocity).is_greater(100.0)
		assert_float(definition.reload_time).is_greater(0.3)
		assert_float(definition.reload_time_empty).is_greater_equal(definition.reload_time - 0.01)
		var magazine := definition.default_magazine as MagazineType
		assert_object(magazine).override_failure_message("%s magazine" % wid).is_not_null()
		assert_int(magazine.capacity).is_greater(0)
		assert_array(magazine.accepted_calibers).override_failure_message(
			"%s caliber" % wid).contains([definition.chambering])
		assert_bool(definition.magazine_families.has(magazine.family)).is_true()
		var ammo := definition.default_ammo as AmmoType
		assert_object(ammo).override_failure_message("%s ammo" % wid).is_not_null()
		assert_str(ammo.caliber).is_equal(definition.chambering)


func test_every_rtv_viewmodel_has_muzzle_arms_materials_and_clips() -> void:
	for wid in _rtv_ids():
		var gid := String(wid).trim_prefix("rtv_")
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		assert_str(definition.viewmodel_scene.resource_path).is_equal(
			"%s/%s/rtv_%s_viewmodel.tscn" % [GUNS_DIR, gid, gid])
		var viewmodel := auto_free(definition.viewmodel_scene.instantiate()) as Node3D
		add_child(viewmodel)
		var muzzle := viewmodel.get_node_or_null(^"Muzzle") as Node3D
		assert_object(muzzle).override_failure_message("%s Muzzle" % wid).is_not_null()
		assert_float(muzzle.position.z).override_failure_message(
			"%s muzzle ahead" % wid).is_less(-0.05)
		var arms := viewmodel.find_child("MS_Arms*", true, false)
		assert_object(arms).override_failure_message("%s arms" % wid).is_not_null()
		assert_bool(arms.is_in_group(&"first_person_arms")).is_true()
		var gun_meshes: Array = []
		for node in viewmodel.find_children("*", "GeometryInstance3D", true, false):
			if not String((node as Node).name).begins_with("MS_Arms"):
				gun_meshes.append(node)
		assert_bool(gun_meshes.is_empty()).is_false()
		for mesh_node: Node in gun_meshes:
			var override: Material = (mesh_node as GeometryInstance3D).material_override
			if override == null:
				override = (mesh_node as MeshInstance3D).get_surface_override_material(0)
			assert_object(override).override_failure_message(
				"%s %s painted" % [wid, (mesh_node as Node).name]).is_not_null()
		var player := viewmodel.get("animation_player") as AnimationPlayer
		assert_object(player).override_failure_message("%s player" % wid).is_not_null()
		for clip: StringName in [definition.anim_idle, definition.anim_reload, definition.anim_reload_empty]:
			assert_bool(player.has_animation(clip)).override_failure_message(
				"%s missing %s" % [wid, clip]).is_true()
		assert_float(player.get_animation(definition.anim_reload).length).override_failure_message(
			"%s reload fit" % wid).is_between(
				definition.reload_time - 0.2, definition.reload_time + 0.1)
		assert_float(player.get_animation(definition.anim_reload_empty).length).is_between(
			definition.reload_time_empty - 0.2, definition.reload_time_empty + 0.1)


func test_every_rtv_slide_bone_exists_when_the_gun_names_one() -> void:
	for wid in _rtv_ids():
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		var viewmodel := auto_free(definition.viewmodel_scene.instantiate()) as Node3D
		add_child(viewmodel)
		var slide_bone := String(viewmodel.get("slide_bone"))
		if slide_bone.is_empty():
			continue
		var skeleton := viewmodel.find_child("Skeleton3D", true, false) as Skeleton3D
		assert_object(skeleton).is_not_null()
		assert_int(skeleton.find_bone(slide_bone)).override_failure_message(
			"%s slide bone %s" % [wid, slide_bone]).is_not_equal(-1)


func test_every_rtv_sound_is_in_the_bank_with_a_muffled_copy() -> void:
	for wid in _rtv_ids():
		for variant: String in [wid, wid + "_suppressed"]:
			var path := "%s/%s.tres" % [DEFINITIONS_DIR, variant]
			if not ResourceLoader.exists(path):
				continue
			var definition := load(path) as WeaponDefinition
			for sound_id: StringName in [definition.fire_sound, definition.reload_sound,
					definition.reload_empty_sound, definition.dry_fire_sound]:
				assert_bool(BANK.sounds.has(sound_id)).override_failure_message(
					"%s no sound %s" % [variant, sound_id]).is_true()
			if definition.fire_sound != &"":
				assert_bool(BANK.sounds.has(
					StringName(String(definition.fire_sound) + "_muffled"))).override_failure_message(
					"%s no muffled shot" % variant).is_true()


func test_suppressed_variants_are_linked_and_quieter() -> void:
	for wid in _rtv_ids():
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		var sup_path := "%s/%s_suppressed.tres" % [DEFINITIONS_DIR, wid]
		if definition.suppressed:
			assert_bool(ResourceLoader.exists(sup_path)).is_false()
			continue
		if not ResourceLoader.exists(sup_path):
			continue
		var alt := load(sup_path) as WeaponDefinition
		assert_object(definition.alt_variant).is_same(alt)
		assert_bool(alt.suppressed).is_true()
		assert_float(alt.noise_radius_m).is_less(definition.noise_radius_m)


func test_every_attachment_definition_loads_with_mesh_and_materials() -> void:
	var ids := _attachment_ids()
	assert_bool(ids.size() >= 20).is_true()
	for aname in ids:
		var definition := load(
			"res://content/weapons/rtv/attachments/%s/attachment.tres" % aname) as AttachmentDefinition
		assert_object(definition).override_failure_message("missing %s" % aname).is_not_null()
		assert_object(definition.mesh).override_failure_message("%s mesh" % aname).is_not_null()
		var mesh := definition.mesh as Mesh
		assert_int(mesh.get_surface_count()).is_greater(0)
		assert_int(definition.surface_materials.size()).is_equal(mesh.get_surface_count())
		if definition.is_laser:
			assert_object(definition.beam_mesh).override_failure_message(
				"%s beam" % aname).is_not_null()


func test_rtv_task1_870_fires_six_pellets_per_pull() -> void:
	var definition := load("%s/rtv_remington870.tres" % DEFINITIONS_DIR) as WeaponDefinition
	assert_str(String(definition.weapon_action)).is_equal("manual")
	assert_int(definition.max_amount).is_equal(8)
	assert_int(definition.pellet_count).is_equal(6)
	var logic := WeaponLogic.new(definition, AmmoInventory.new(6))
	assert_int(logic.magazine).is_equal(9)
	assert_int(logic.update(1.0 / 60.0, true, true)).is_equal(1)
	assert_int(logic.fired_ammo.size()).is_equal(6)
	for ammo_id: StringName in logic.fired_ammo:
		assert_str(String(ammo_id)).is_equal(String(definition.default_ammo.id))
	assert_str(String(logic.chambered)).is_empty()


func test_rtv_task1_870_refuses_insert_at_max_tube_but_pump_cycles() -> void:
	var definition := load("%s/rtv_remington870.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var inventory := AmmoInventory.new(6)
	var logic := WeaponLogic.new(definition, inventory)
	assert_int(logic.tube.size()).is_equal(8)
	assert_bool(logic.insert_from_loose()).is_false()
	assert_str(String(logic.reload_block)).is_equal("full")
	assert_int(logic.tube.size()).is_equal(8)
	assert_int(inventory.loose_count(definition.default_ammo.id)).is_equal(0)
	logic.update(1.0 / 60.0, true, true)
	assert_str(String(logic.chambered)).is_empty()
	assert_bool(logic.pump()).is_true()
	assert_str(String(logic.chambered)).is_equal(String(definition.default_ammo.id))
	assert_int(logic.tube.size()).is_equal(7)


func test_rtv_task1_mosin_bolt_cycle_needs_pump() -> void:
	var definition := load("%s/rtv_mosin.tres" % DEFINITIONS_DIR) as WeaponDefinition
	assert_str(String(definition.weapon_action)).is_equal("bolt")
	assert_int(definition.max_amount).is_equal(5)
	var logic := WeaponLogic.new(definition, AmmoInventory.new(6))
	assert_int(logic.magazine).is_equal(6)
	assert_int(logic.update(1.0 / 60.0, true, true)).is_equal(1)
	assert_str(String(logic.chambered)).is_empty()
	assert_int(logic.update(1.0 / 60.0, true, true)).is_equal(0)
	assert_bool(logic.pump()).is_true()
	assert_str(String(logic.chambered)).is_equal(String(definition.default_ammo.id))
	assert_int(logic.tube.size()).is_equal(4)


func test_rtv_task1_jam_blocks_fire_and_clear_restores_fifty() -> void:
	var definition := load("%s/rtv_mosin.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var logic := WeaponLogic.new(definition, AmmoInventory.new(6))
	logic.condition = 0.0
	assert_bool(logic.is_jammed()).is_true()
	assert_bool(logic.can_reload()).is_true()
	assert_int(logic.update(1.0 / 60.0, true, true)).is_equal(0)
	assert_str(String(logic.reload_block)).is_equal("jammed")
	assert_bool(logic.start_reload()).is_true()
	assert_bool(logic.reload_is_empty).is_true()
	for i: int in 80:
		logic.update(1.0 / 60.0, false, false)
	assert_bool(logic.is_reloading).is_false()
	assert_float(logic.condition).is_equal(50.0)
	assert_bool(logic.is_jammed()).is_false()


func test_rtv_task1_condition_and_tube_survive_save_round_trip() -> void:
	var definition := load("%s/rtv_mosin.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var logic := WeaponLogic.new(definition, AmmoInventory.new(6))
	logic.condition = 0.0
	var saved: Dictionary = logic.to_dict()
	assert_float(float(saved["condition"])).is_equal(0.0)
	assert_int((saved["tube"] as Array).size()).is_equal(5)
	var restored := WeaponLogic.new(definition, AmmoInventory.new(6))
	restored.load_dict(saved, InventoryCatalog.default())
	assert_float(restored.condition).is_equal(0.0)
	assert_array(restored.tube).is_equal(logic.tube)
	assert_str(String(restored.chambered)).is_equal(String(logic.chambered))
	assert_bool(restored.is_jammed()).is_true()
	var pristine := WeaponLogic.new(definition, AmmoInventory.new(6))
	pristine.load_dict({"chambered": "", "magazine": null}, InventoryCatalog.default())
	assert_float(pristine.condition).is_equal(100.0)
	assert_array(pristine.tube).is_empty()
	assert_bool(pristine.is_jammed()).is_false()


func test_rtv_task2_every_gun_names_banked_task2_sounds() -> void:
	for wid in _rtv_ids():
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		# Universal: every gun inspects, checks, toggles firemode clicks, jams, tails and drops casings.
		for sound_id: StringName in [definition.inspect_sound, definition.check_sound,
				definition.firemode_sound, definition.malfunction_sound,
				definition.malfunction_clear_sound, definition.tail_sound,
				definition.casing_sound]:
			assert_str(String(sound_id)).override_failure_message(
				"%s empty task2 sound" % wid).is_not_empty()
			assert_bool(BANK.sounds.has(sound_id)).override_failure_message(
				"%s no bank sound %s" % [wid, sound_id]).is_true()
		# Conditional: manual guns insert, magazine guns attach; banked when named.
		for sound_id: StringName in [definition.insert_start_sound, definition.insert_sound,
				definition.insert_end_sound, definition.magazine_attach_sound]:
			if sound_id == &"":
				continue
			assert_bool(BANK.sounds.has(sound_id)).override_failure_message(
				"%s no bank sound %s" % [wid, sound_id]).is_true()
		if definition.weapon_action == &"manual" or definition.weapon_action == &"bolt":
			assert_str(String(definition.insert_sound)).override_failure_message(
				"%s no insert sound" % wid).is_not_empty()
			assert_str(String(definition.magazine_attach_sound)).override_failure_message(
				"%s names attach sound" % wid).is_empty()
		else:
			assert_str(String(definition.magazine_attach_sound)).override_failure_message(
				"%s no attach sound" % wid).is_not_empty()


func test_rtv_task2_inspect_check_clips_exist() -> void:
	for wid in _rtv_ids():
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		assert_str(String(definition.anim_inspect)).override_failure_message(
			"%s no inspect clip" % wid).is_not_empty()
		assert_str(String(definition.anim_check)).override_failure_message(
			"%s no check clip" % wid).is_not_empty()
		var viewmodel := auto_free(definition.viewmodel_scene.instantiate()) as Node3D
		add_child(viewmodel)
		var player := viewmodel.get("animation_player") as AnimationPlayer
		assert_object(player).override_failure_message("%s player" % wid).is_not_null()
		assert_bool(player.has_animation(definition.anim_inspect)).override_failure_message(
			"%s missing %s" % [wid, definition.anim_inspect]).is_true()
		assert_bool(player.has_animation(definition.anim_check)).override_failure_message(
			"%s missing %s" % [wid, definition.anim_check]).is_true()


func test_rtv_task2_full_tube_refuse_emits_toast() -> void:
	var definition := load("%s/rtv_remington870.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var weapon := auto_free(Weapon.new()) as Weapon
	weapon.definition = definition
	add_child(weapon)
	weapon.attach_inventory(AmmoInventory.new(6))
	var inventory: AmmoInventory = weapon.logic.inventory
	var loose_before: int = inventory.loose_count(definition.default_ammo.id)
	var toasts: Array[String] = []
	var listener := func(text: String) -> void: toasts.append(text)
	EventBus.toast_requested.connect(listener)
	var intent := InputIntent.new()
	intent.reload = true
	weapon.physics_update(intent, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	EventBus.toast_requested.disconnect(listener)
	assert_array(toasts).contains(["TUBE FULL"])
	assert_int(weapon.logic.tube.size()).is_equal(8)
	assert_int(inventory.loose_count(definition.default_ammo.id)).is_equal(loose_before)
	# The pump still cycles after the refuse: empty the chamber, then pump.
	weapon.logic.chambered = &""
	assert_bool(weapon.logic.pump()).is_true()
	assert_int(weapon.logic.tube.size()).is_equal(7)


## Final fix wave: the R-key manual path is silent without this — a pump plays
## the reload clip + sound, a tube top-up plays insert_sound (reload_sound when
## empty), both through the single cancellable reload voice. Observed with the
## Audio.sound_played spy (test_audio.gd pattern): play_2d emits synchronously.
func test_rtv_final_pump_insert_feedback() -> void:
	var definition := load("%s/rtv_remington870.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var weapon := auto_free(Weapon.new()) as Weapon
	weapon.definition = definition
	add_child(weapon)
	var pouches := AmmoInventory.new(6)
	pouches.add_loose(definition.default_ammo.id, 5)
	weapon.attach_inventory(pouches)
	var played: Array[StringName] = []
	var recorder := func(id: StringName, _bus: StringName) -> void: played.append(id)
	Audio.sound_played.connect(recorder)
	# Empty chamber, rounds in the tube: R pumps and the reload sound plays.
	weapon.logic.chambered = &""
	assert_int(weapon.logic.tube.size()).is_greater(0)
	var pump_intent := InputIntent.new()
	pump_intent.reload = true
	weapon.physics_update(pump_intent, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.logic.chambered != &"").is_true()
	assert_array(played).contains([definition.reload_sound])
	# Chamber loaded, tube with space: R tops the tube and the insert sound plays.
	played.clear()
	var insert_intent := InputIntent.new()
	insert_intent.reload = true
	weapon.physics_update(insert_intent, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_int(weapon.logic.tube.size()).is_equal(8)
	assert_array(played).contains([definition.insert_sound])
	Audio.sound_played.disconnect(recorder)


func test_shaders_global_textures_and_extra_recordings_came_over() -> void:
	var missing: Array[String] = []
	for shader: String in ["Standard", "Lighting", "Reticle", "PIP", "Mask", "Scope",
			"Objective", "Alpha", "Laser"]:
		if not ResourceLoader.exists("res://content/weapons/rtv/shaders/%s.gdshader" % shader) \
				and not ResourceLoader.exists(
					"res://content/weapons/rtv/shaders/%s.gdshaderinc" % shader):
			missing.append(shader)
	assert_array(missing).is_empty()
	for shader: String in ["Standard", "Reticle", "PIP", "Mask", "Scope", "Objective",
			"Alpha", "Laser"]:
		var parsed := load("res://content/weapons/rtv/shaders/%s.gdshader" % shader) as Shader
		assert_object(parsed).override_failure_message(
			"no shader %s" % shader).is_not_null()
	for texture: String in ["TX_Specular", "TX_Mask_Noise", "TX_Ripples"]:
		assert_bool(ResourceLoader.exists(
			"res://content/weapons/rtv/textures/global/%s.png" % texture)).is_true()
	for recording: String in ["res://content/audio/rtv/character/footsteps/Footstep_Concrete_01.wav",
			"res://content/audio/rtv/effects/water/Swim_Surface_01.wav",
			"res://content/audio/rtv/ui/UI_Click.wav"]:
		assert_bool(ResourceLoader.exists(recording)).override_failure_message(
			"no recording %s" % recording).is_true()


const PLAYER_SCENE: PackedScene = preload("res://game/player/player.tscn")


## A synthetic optic on the AK12 Kobra mount (rail:true): real range data is
## all zero (no shipped optic slides), so rail motion is proven with explicit
## [rail_min_m, rail_max_m] like the unit tests.
func _rtv_task3_test_optic() -> AttachmentDefinition:
	var optic := AttachmentDefinition.new()
	optic.id = &"rtv_att_kobra"
	optic.subtype = &"optic"
	optic.scope = false
	optic.rail_min_m = 0.11
	optic.rail_max_m = 0.24
	return optic


func _rtv_task3_viewmodel(definition: WeaponDefinition) -> Node3D:
	var viewmodel := auto_free(definition.viewmodel_scene.instantiate()) as Node3D
	add_child(viewmodel)
	return viewmodel


func test_rtv_task3_every_gun_lists_mounts_and_every_attachment_mounts() -> void:
	var matched: Dictionary = {}
	var bare: Array[String] = []
	for wid in _rtv_ids():
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		var viewmodel := _rtv_task3_viewmodel(definition)
		var keys: Array = viewmodel.call("mount_keys")
		if keys.is_empty():
			bare.append(String(wid))
			continue
		var table: Dictionary = viewmodel.get_script().get_script_constant_map()["MOUNT_TABLE"]
		for key: Variant in keys:
			matched[String(key).to_lower()] = true
			var mount: Dictionary = table[key] as Dictionary
			var raw: String = String(mount.get("transform", ""))
			if raw == "":
				continue
			assert_bool(str_to_var(raw) is Transform3D).override_failure_message(
				"%s mount %s transform" % [wid, String(key)]).is_true()
	# Only the mountless sandbox rigs ship bare (Jatimatic, KP-31, Makarov):
	# fitting there shows nothing, seats nothing and reports zero height.
	assert_array(bare).contains(["rtv_jatimatic", "rtv_kp31", "rtv_makarov"])
	assert_int(bare.size()).is_equal(3)
	for wid: String in bare:
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		var viewmodel := _rtv_task3_viewmodel(definition)
		viewmodel.call("set_fitted", _rtv_task3_test_optic(), null, null)
		assert_object(viewmodel.find_child("Fitted_*", true, false)).is_null()
		assert_float(float(viewmodel.call("fitted_optic_height"))).is_equal_approx(0.0, 0.0001)
		assert_float(float(viewmodel.call("set_rail_position", 9.0))).is_equal_approx(0.0, 0.0001)
	for aname in _attachment_ids():
		var aid := aname.to_lower()
		assert_bool(matched.get(aid, false)).override_failure_message(
			"%s mounts nowhere" % aname).is_true()


func test_rtv_task3_suppressor_pushes_muzzle() -> void:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var viewmodel := _rtv_task3_viewmodel(definition)
	var base: Vector3 = viewmodel.get("muzzle_position")
	var pbs := load("res://content/weapons/rtv/attachments/pbs/attachment.tres") as AttachmentDefinition
	viewmodel.call("set_fitted", null, pbs, null)
	var got: Vector3 = viewmodel.get("muzzle_position")
	assert_float(got.z).is_equal_approx(base.z - 0.2, 0.0001)
	var muzzle := viewmodel.get_node(^"Muzzle") as Node3D
	assert_float(muzzle.position.z).is_equal_approx(base.z - 0.2, 0.0001)
	assert_object(viewmodel.find_child("Fitted_PBS", true, false)).override_failure_message(
		"ak12 no PBS node").is_not_null()
	viewmodel.call("set_fitted", null, null, null)
	var cleared: Vector3 = viewmodel.get("muzzle_position")
	assert_float(cleared.z).is_equal_approx(base.z, 0.0001)
	var stowed := viewmodel.find_child("Fitted_PBS", true, false) as Node3D
	assert_bool(stowed == null or not stowed.visible).override_failure_message(
		"ak12 PBS still shown").is_true()


func test_rtv_task3_scope_folds_sights() -> void:
	var acog := load("res://content/weapons/rtv/attachments/acog/attachment.tres") as AttachmentDefinition
	var kobra := load("res://content/weapons/rtv/attachments/kobra/attachment.tres") as AttachmentDefinition
	assert_bool(acog.scope).is_true()
	assert_bool(kobra.scope).is_false()
	for gid: String in ["hk416", "m4a1", "mk18"]:
		var definition := load("%s/rtv_%s.tres" % [DEFINITIONS_DIR, gid]) as WeaponDefinition
		var viewmodel := _rtv_task3_viewmodel(definition)
		var skeleton := viewmodel.find_child("Skeleton3D", true, false) as Skeleton3D
		var back_bone := String(viewmodel.get("back_sight_bone"))
		assert_int(skeleton.find_bone(back_bone)).override_failure_message(
			"%s no %s" % [gid, back_bone]).is_not_equal(-1)
		viewmodel.call("set_fitted", acog, null, null)
		var back_idx: int = skeleton.find_bone(back_bone)
		assert_float(skeleton.get_bone_pose_rotation(back_idx).get_angle()).override_failure_message(
			"%s back unfolded" % gid).is_equal_approx(1.6, 0.01)
		var front_bone := String(viewmodel.get("front_sight_bone"))
		if not front_bone.is_empty():
			var front_idx: int = skeleton.find_bone(front_bone)
			assert_int(front_idx).override_failure_message(
				"%s no %s" % [gid, front_bone]).is_not_equal(-1)
			assert_float(skeleton.get_bone_pose_rotation(front_idx).get_angle()).override_failure_message(
				"%s front unfolded" % gid).is_equal_approx(1.6, 0.01)
		viewmodel.call("set_fitted", kobra, null, null)
		assert_float(skeleton.get_bone_pose_rotation(back_idx).get_angle()).override_failure_message(
			"%s back folded for a dot" % gid).is_equal_approx(0.0, 0.01)
		viewmodel.call("set_fitted", null, null, null)
		assert_float(skeleton.get_bone_pose_rotation(back_idx).get_angle()).override_failure_message(
			"%s back folded when bare" % gid).is_equal_approx(0.0, 0.01)


func test_rtv_task3_fixed_sights_ignore_scopes() -> void:
	var acog := load("res://content/weapons/rtv/attachments/acog/attachment.tres") as AttachmentDefinition
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var viewmodel := _rtv_task3_viewmodel(definition)
	assert_str(String(viewmodel.get("back_sight_bone"))).is_empty()
	viewmodel.call("set_fitted", acog, null, null)
	var node := viewmodel.find_child("Fitted_ACOG", true, false) as Node3D
	assert_object(node).override_failure_message(
		"ak12 no ACOG node").is_not_null()
	# Shipped ranges are 0/0 (fixed): the optic seats at its mount transform,
	# never snapped to the origin.
	var table: Dictionary = viewmodel.get_script().get_script_constant_map()["MOUNT_TABLE"]
	var mount_z: float = (str_to_var(String((table["ACOG"] as Dictionary)["transform"])) as Transform3D).origin.z
	assert_float(mount_z).is_greater(0.0)
	assert_float(node.transform.origin.z).is_equal_approx(mount_z, 0.0001)


func test_rtv_task3_rail_slides_and_clamps() -> void:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var viewmodel := _rtv_task3_viewmodel(definition)
	viewmodel.call("set_fitted", _rtv_task3_test_optic(), null, null)
	var node := viewmodel.find_child("Fitted_Kobra", true, false) as Node3D
	assert_object(node).override_failure_message("ak12 no Kobra node").is_not_null()
	var mount_z: float = node.transform.origin.z
	assert_float(float(viewmodel.call("set_rail_position", 9.0))).is_equal_approx(0.24 - mount_z, 0.0001)
	assert_float(node.transform.origin.z).is_equal_approx(0.24, 0.0001)
	assert_float(float(viewmodel.call("set_rail_position", -9.0))).is_equal_approx(0.11 - mount_z, 0.0001)
	assert_float(node.transform.origin.z).is_equal_approx(0.11, 0.0001)
	assert_float(float(viewmodel.call("slide_rail", 1))).is_equal_approx(0.11 - mount_z + 0.01, 0.0001)
	assert_float(float(viewmodel.call("set_rail_position", 0.0))).is_equal_approx(0.0, 0.0001)
	assert_float(node.transform.origin.z).is_equal_approx(mount_z, 0.0001)
	viewmodel.call("set_fitted", null, null, null)
	assert_float(float(viewmodel.call("set_rail_position", 9.0))).is_equal_approx(0.0, 0.0001)


func test_rtv_task3_aim_offset_uses_mount_height() -> void:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var weapon := auto_free(Weapon.new()) as Weapon
	weapon.definition = definition
	add_child(weapon)
	assert_float(weapon.aim_offset_m()).is_equal_approx(0.0, 0.0001)
	var kobra := load("res://content/weapons/rtv/attachments/kobra/attachment.tres") as AttachmentDefinition
	weapon.set_fitted(kobra, null, null)
	var height: float = float(weapon.get("_viewmodel").call("fitted_optic_height"))
	assert_float(height).is_greater(0.0)
	assert_float(weapon.aim_offset_m()).is_equal_approx(height - OpticRules.IRON_HEIGHT_M, 0.0001)
	var hmr := load("res://content/weapons/rtv/attachments/hmr/attachment.tres") as AttachmentDefinition
	weapon.set_fitted(hmr, null, null)
	weapon.secondary_sight_flipped = true
	var flipped: float = float(weapon.get("_viewmodel").call("fitted_optic_height")) + hmr.secondary_height_m
	assert_float(flipped).is_greater(height)
	assert_float(weapon.aim_offset_m()).is_equal_approx(flipped - OpticRules.IRON_HEIGHT_M, 0.0001)
	weapon.set_fitted(null, null, null)
	assert_float(weapon.aim_offset_m()).is_equal_approx(0.0, 0.0001)


func test_rtv_task3_alt_flips_and_wheel_slides() -> void:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var weapon := auto_free(Weapon.new()) as Weapon
	weapon.definition = definition
	add_child(weapon)
	weapon.attach_inventory(AmmoInventory.new(6))
	var optic := _rtv_task3_test_optic()
	optic.secondary_sight = true
	weapon.set_fitted(optic, null, null)
	weapon.aim_blend = 1.0
	var flip := InputIntent.new()
	flip.aim = true
	flip.sight_flip_pressed = true
	weapon.physics_update(flip, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.secondary_sight_flipped).is_true()
	weapon.physics_update(flip, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.secondary_sight_flipped).is_false()
	var slide := InputIntent.new()
	slide.rail_delta = 1
	var node := weapon.get("_viewmodel").find_child("Fitted_Kobra", true, false) as Node3D
	var seated_z: float = node.transform.origin.z
	weapon.physics_update(slide, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_float(weapon.rail_position_m).is_equal_approx(0.01, 0.0001)
	assert_float(node.transform.origin.z).is_equal_approx(seated_z + 0.01, 0.0001)


## A PIP scope (ACOG) on the AK12 Kobra rail mount: Task 4 tests fit real
## attachments and drive the real ArmsViewmodel/Weapon pair.
func _rtv_task4_weapon() -> Weapon:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var weapon := auto_free(Weapon.new()) as Weapon
	weapon.definition = definition
	add_child(weapon)
	weapon.attach_inventory(AmmoInventory.new(6))
	return weapon


func test_rtv_task4_pip_viewport_camera_setup() -> void:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var viewmodel := _rtv_task3_viewmodel(definition)
	var acog := load("res://content/weapons/rtv/attachments/acog/attachment.tres") as AttachmentDefinition
	assert_bool(acog.has_pip_view).is_true()
	viewmodel.call("set_fitted", acog, null, null)
	viewmodel.call("set_pip", true, 1)
	var viewport := viewmodel.get_node_or_null(^"PIPViewport") as SubViewport
	assert_object(viewport).override_failure_message("ak12 no PIPViewport").is_not_null()
	assert_int(viewport.render_target_update_mode).is_equal(SubViewport.UPDATE_ALWAYS)
	var camera := viewport.get_node_or_null(^"PIPCamera") as Camera3D
	assert_object(camera).override_failure_message("ak12 no PIPCamera").is_not_null()
	assert_bool((camera.cull_mask & ArmsViewmodel.VIEWMODEL_LAYER) == 0).override_failure_message(
		"pip camera draws the viewmodel").is_true()
	assert_float(camera.fov).is_equal_approx(PipRules.fov_for_step(1), 0.001)
	assert_str(String(viewmodel.call("pip_lens_material"))).is_equal("pip")


func test_rtv_task4_plain_optic_has_no_viewport() -> void:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var viewmodel := _rtv_task3_viewmodel(definition)
	var kobra := load("res://content/weapons/rtv/attachments/kobra/attachment.tres") as AttachmentDefinition
	assert_bool(kobra.has_pip_view).is_false()
	viewmodel.call("set_fitted", kobra, null, null)
	viewmodel.call("set_pip", true, 1)
	assert_object(viewmodel.get_node_or_null(^"PIPViewport")).is_null()
	assert_str(String(viewmodel.call("pip_lens_material"))).is_equal("mask")


func test_rtv_task4_pip_enables_only_while_aiming() -> void:
	var weapon := _rtv_task4_weapon()
	var acog := load("res://content/weapons/rtv/attachments/acog/attachment.tres") as AttachmentDefinition
	weapon.set_fitted(acog, null, null)
	var viewmodel: Node3D = weapon.get("_viewmodel")
	# Equip creates the viewport but leaves it off until the raise finishes.
	var viewport := viewmodel.get_node_or_null(^"PIPViewport") as SubViewport
	assert_object(viewport).override_failure_message("no viewport on equip").is_not_null()
	assert_int(viewport.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
	weapon.visual_aim = 1.0
	weapon._process(1.0 / 60.0)
	assert_int(viewport.render_target_update_mode).is_equal(SubViewport.UPDATE_ALWAYS)
	weapon.visual_aim = 0.0
	weapon._process(1.0 / 60.0)
	assert_int(viewport.render_target_update_mode).is_equal(SubViewport.UPDATE_DISABLED)
	assert_str(String(viewmodel.call("pip_lens_material"))).is_equal("mask")


func test_rtv_task4_pip_camera_copies_optic_transform() -> void:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var viewmodel := _rtv_task3_viewmodel(definition)
	var acog := load("res://content/weapons/rtv/attachments/acog/attachment.tres") as AttachmentDefinition
	viewmodel.call("set_fitted", acog, null, null)
	var node := viewmodel.find_child("Fitted_ACOG", true, false) as Node3D
	assert_object(node).is_not_null()
	node.transform.origin += Vector3(0.0, 0.01, 0.02)
	viewmodel.call("set_pip", true, 2)
	var camera := (viewmodel.get_node(^"PIPViewport") as SubViewport).get_node(^"PIPCamera") as Camera3D
	assert_vector(camera.global_transform.origin).is_equal_approx(
		node.global_transform.origin, Vector3(0.0001, 0.0001, 0.0001))
	assert_float(camera.fov).is_equal_approx(PipRules.fov_for_step(2), 0.001)


func test_rtv_task4_variable_wheel_steps_change_fov() -> void:
	var weapon := _rtv_task4_weapon()
	var vudu := load("res://content/weapons/rtv/attachments/vudu/attachment.tres") as AttachmentDefinition
	assert_bool(vudu.variable_zoom).is_true()
	weapon.set_fitted(vudu, null, null)
	weapon.aim_blend = 1.0
	var zoom := InputIntent.new()
	zoom.aim = true
	zoom.zoom_step = 1
	weapon.physics_update(zoom, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_int(weapon.pip_zoom_step).is_equal(1)
	assert_float(weapon.current_ads_fov()).is_equal_approx(PipRules.fov_for_step(1), 0.001)
	weapon.physics_update(zoom, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_int(weapon.pip_zoom_step).is_equal(2)
	assert_vector(weapon.pip_reticle_size()).is_equal_approx(vudu.reticle_size_pip, Vector3(0.0001, 0.0001, 0.0001))


func test_rtv_task4_plain_wheel_ignored_while_aiming() -> void:
	var weapon := _rtv_task4_weapon()
	var kobra := load("res://content/weapons/rtv/attachments/kobra/attachment.tres") as AttachmentDefinition
	weapon.set_fitted(kobra, null, null)
	weapon.aim_blend = 1.0
	var zoom := InputIntent.new()
	zoom.aim = true
	zoom.zoom_step = 1
	weapon.physics_update(zoom, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_int(weapon.pip_zoom_step).is_equal(0)
	assert_float(weapon.current_ads_fov()).is_equal_approx(weapon.definition.ads_fov, 0.001)
	assert_vector(weapon.pip_reticle_size()).is_equal_approx(kobra.reticle_size, Vector3(0.0001, 0.0001, 0.0001))


func test_rtv_task4_secondary_flip_disables_pip() -> void:
	var weapon := _rtv_task4_weapon()
	var hmr := load("res://content/weapons/rtv/attachments/hmr/attachment.tres") as AttachmentDefinition
	assert_bool(hmr.secondary_sight).is_true()
	weapon.set_fitted(hmr, null, null)
	assert_bool(weapon.pip_available()).is_true()
	assert_vector(weapon.pip_reticle_size()).is_equal_approx(hmr.reticle_size_pip, Vector3(0.0001, 0.0001, 0.0001))
	weapon.aim_blend = 1.0
	var flip := InputIntent.new()
	flip.aim = true
	flip.sight_flip_pressed = true
	weapon.physics_update(flip, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.secondary_sight_flipped).is_true()
	assert_bool(weapon.pip_available()).is_false()
	assert_vector(weapon.pip_reticle_size()).is_equal_approx(hmr.reticle_size, Vector3(0.0001, 0.0001, 0.0001))
	assert_float(weapon.current_ads_fov()).is_equal_approx(weapon.definition.ads_fov, 0.001)


func test_rtv_task4_pip_lens_materials_are_node_local() -> void:
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var viewmodel := _rtv_task3_viewmodel(definition)
	var acog := load("res://content/weapons/rtv/attachments/acog/attachment.tres") as AttachmentDefinition
	viewmodel.call("set_fitted", acog, null, null)
	viewmodel.call("set_pip", true, 1)
	var node := viewmodel.find_child("Fitted_ACOG", true, false) as MeshInstance3D
	assert_object(node).override_failure_message("ak12 no ACOG node").is_not_null()
	assert_int(node.mesh.get_surface_count()).is_equal(acog.surface_materials.size())
	for surface: int in node.mesh.get_surface_count():
		assert_object(node.get_surface_override_material(surface)).override_failure_message(
			"%s surface %d has no override" % [String(acog.id), surface]).is_not_null()
		assert_bool(node.get_surface_override_material(surface) != acog.surface_materials[surface]).override_failure_message(
			"pip lens shares the attachment material").is_true()


## A fitted laser (ANPEQ) on the AK12 mount: Task 5 tests drive the real
## ArmsViewmodel/Weapon pair; the beam mesh is the shared MS_Laser_Beam.
func _rtv_task5_laser() -> AttachmentDefinition:
	return load("res://content/weapons/rtv/attachments/anpeq/attachment.tres") as AttachmentDefinition


func test_rtv_task5_laser_toggles_beam_on_press() -> void:
	var weapon := _rtv_task4_weapon()
	var anpeq := _rtv_task5_laser()
	assert_bool(anpeq.is_laser).is_true()
	assert_object(anpeq.beam_mesh).is_not_null()
	weapon.set_fitted(null, null, anpeq)
	var viewmodel: Node3D = weapon.get("_viewmodel")
	assert_bool(bool(viewmodel.call("laser_beam_visible"))).is_false()
	var press := InputIntent.new()
	press.laser_pressed = true
	weapon.physics_update(press, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.laser_on).is_true()
	assert_bool(bool(viewmodel.call("laser_beam_visible"))).is_true()
	var again := InputIntent.new()
	again.laser_pressed = true
	weapon.physics_update(again, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.laser_on).is_false()
	assert_bool(bool(viewmodel.call("laser_beam_visible"))).is_false()


func test_rtv_task5_laser_bare_gun_ignores_press() -> void:
	var weapon := _rtv_task4_weapon()
	weapon.set_fitted(null, null, null)
	var press := InputIntent.new()
	press.laser_pressed = true
	weapon.physics_update(press, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.laser_on).is_false()
	var viewmodel: Node3D = weapon.get("_viewmodel")
	assert_bool(bool(viewmodel.call("laser_beam_visible"))).is_false()


func test_rtv_task5_laser_survives_save_round_trip() -> void:
	var player := auto_free(PLAYER_SCENE.instantiate()) as Player
	add_child(player)
	for i: int in 5:
		await get_tree().physics_frame
	var weapon: Weapon = player.weapon
	assert_str(String(weapon.base_id)).is_equal("rtv_ak12")
	weapon.set_fitted(null, null, _rtv_task5_laser())
	var press := InputIntent.new()
	press.laser_pressed = true
	weapon.physics_update(press, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.laser_on).is_true()
	var state: Dictionary = player.save_state()
	var entry: Dictionary = state["loadout"][0] as Dictionary
	assert_bool(bool(entry["laser"])).is_true()
	weapon.set_laser(false)
	assert_bool(weapon.laser_on).is_false()
	player.load_state(state)
	assert_bool(weapon.laser_on).is_true()
	# The beam itself rides the loadout-time fit: refitting restores it lit.
	weapon.set_fitted(null, null, _rtv_task5_laser())
	assert_bool(bool((weapon.get("_viewmodel") as Node3D).call("laser_beam_visible"))).is_true()


func test_rtv_task5_laser_coexists_with_variant_swap() -> void:
	var weapon := _rtv_task4_weapon()
	weapon.set_fitted(null, null, _rtv_task5_laser())
	assert_int(weapon.variant_index).is_equal(0)
	var laser_press := InputIntent.new()
	laser_press.laser_pressed = true
	weapon.physics_update(laser_press, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.laser_on).is_true()
	var swap := InputIntent.new()
	swap.attachment_toggled = true
	weapon.physics_update(swap, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_int(weapon.variant_index).is_equal(1)
	assert_bool(weapon.laser_on).is_true()
	var viewmodel: Node3D = weapon.get("_viewmodel")
	assert_bool(bool(viewmodel.call("laser_beam_visible"))).is_true()
	# Let the swap finish, then L toggles the beam without touching the variant.
	for i: int in 60:
		weapon.physics_update(InputIntent.new(), 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	var laser_again := InputIntent.new()
	laser_again.laser_pressed = true
	weapon.physics_update(laser_again, 1.0 / 60.0, null, Transform3D.IDENTITY, 0.0, false)
	assert_bool(weapon.laser_on).is_false()
	assert_int(weapon.variant_index).is_equal(1)
	assert_bool(bool(viewmodel.call("laser_beam_visible"))).is_false()


func test_rtv_task3_rail_survives_save_round_trip() -> void:
	var player := auto_free(PLAYER_SCENE.instantiate()) as Player
	add_child(player)
	for i: int in 5:
		await get_tree().physics_frame
	var weapon: Weapon = player.weapon
	assert_str(String(weapon.base_id)).is_equal("rtv_ak12")
	weapon.set_fitted(_rtv_task3_test_optic(), null, null)
	weapon.set_rail_position(0.05)
	var state: Dictionary = player.save_state()
	var entry: Dictionary = state["loadout"][0] as Dictionary
	assert_str(String(entry["id"])).is_equal("rtv_ak12")
	assert_float(float(entry["rail"])).is_equal_approx(0.05, 0.0001)
	weapon.set_rail_position(0.0)
	assert_float(weapon.rail_position_m).is_equal_approx(0.0, 0.0001)
	player.load_state(state)
	assert_float(weapon.rail_position_m).is_equal_approx(0.05, 0.0001)
	assert_float(float(weapon.get("_viewmodel").call("set_rail_position", 0.05))).is_equal_approx(0.05, 0.0001)


## Task 6 feel pass: pistols aim over low slide sights (the spec 2.95 cm),
## long guns over the tallest sight/body/optic hardware on the art.
const TASK6_PISTOLS: Array[String] = [
	"rtv_colt1911", "rtv_glock17", "rtv_hpda", "rtv_makarov", "rtv_p320"]
const TASK6_PISTOL_SIGHT_H_M: float = 0.0295


## Idle-posed viewmodel in the tree, like the measure tool (spec method).
func _rtv_task6_viewmodel(definition: WeaponDefinition) -> Node3D:
	var viewmodel := auto_free(definition.viewmodel_scene.instantiate()) as Node3D
	add_child(viewmodel)
	var player: AnimationPlayer = viewmodel.find_child(
		"AnimationPlayer", true, false) as AnimationPlayer
	if player != null and definition.anim_idle != &"" \
			and player.has_animation(definition.anim_idle):
		player.play(definition.anim_idle)
		player.seek(0.0, true)
	return viewmodel


## Sight height over the bore at Idle 0, in viewmodel space: the spec pistol
## constant, else the tallest sight/body/optic mesh top (the same rule as
## tools/weapons/measure_muzzle.py).
func _rtv_task6_sight_height(wid: String, viewmodel: Node3D) -> float:
	if wid in TASK6_PISTOLS:
		return TASK6_PISTOL_SIGHT_H_M
	var inverse: Transform3D = viewmodel.global_transform.affine_inverse()
	var best: float = -1.0
	for node: Node in viewmodel.find_children("*", "MeshInstance3D", true, false):
		var lnm: String = String((node as Node).name).to_lower()
		if lnm.begins_with("ms_arms"):
			continue
		if not (lnm.contains("sight") or lnm.contains("optic") or lnm.ends_with("_body")):
			continue
		var mi: MeshInstance3D = node as MeshInstance3D
		var aabb: AABB = mi.get_aabb()
		var top: Vector3 = inverse * (mi.global_transform * (aabb.position \
			+ Vector3(aabb.size.x * 0.5, aabb.size.y, aabb.size.z * 0.5)))
		best = maxf(best, top.y)
	return best


## Right-hand grip at Idle 0, in viewmodel space (RightHand, else the rig's
## wrist fallbacks, the same order PlayerBody uses).
func _rtv_task6_grip(viewmodel: Node3D) -> Vector3:
	var skeleton: Skeleton3D = viewmodel.find_child(
		"Skeleton3D", true, false) as Skeleton3D
	assert_object(skeleton).is_not_null()
	var inverse: Transform3D = viewmodel.global_transform.affine_inverse()
	for bone: String in ["RightHand", "Wrist_R", "R_wrist_025", "hand_R"]:
		var idx: int = skeleton.find_bone(bone)
		if idx >= 0:
			# The bone pose is skeleton-relative (see PlayerBody._hand_from_gun):
			# walk it to the world first, then back into viewmodel space.
			var world: Vector3 = skeleton.global_transform \
				* skeleton.get_bone_global_pose(idx).origin
			return inverse * world
	return Vector3.INF


func test_rtv_task6_muzzle_and_hip_are_sane() -> void:
	for wid: StringName in _rtv_ids():
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		var viewmodel: Node3D = _rtv_task6_viewmodel(definition)
		var muzzle := viewmodel.get_node_or_null(^"Muzzle") as Node3D
		assert_object(muzzle).override_failure_message(
			"%s Muzzle" % wid).is_not_null()
		assert_float(muzzle.position.x).override_failure_message(
			"%s muzzle centered" % wid).is_equal_approx(0.0, 0.002)
		assert_float(muzzle.position.y).override_failure_message(
			"%s muzzle on bore line" % wid).is_equal_approx(0.0, 0.002)
		assert_float(muzzle.position.z).override_failure_message(
			"%s muzzle ahead" % wid).is_less(-0.05)
		assert_float(definition.viewmodel_hip_position.x).override_failure_message(
			"%s hip right of camera" % wid).is_greater(0.0)
		assert_float(definition.viewmodel_hip_position.y).override_failure_message(
			"%s hip below eye" % wid).is_less(0.0)


func test_rtv_task6_ads_matches_measured_sight_height() -> void:
	for wid: StringName in _rtv_ids():
		var id_string: String = String(wid)
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		var viewmodel: Node3D = _rtv_task6_viewmodel(definition)
		var muzzle := viewmodel.get_node_or_null(^"Muzzle") as Node3D
		var sight_h: float = _rtv_task6_sight_height(id_string, viewmodel)
		assert_bool(sight_h > 0.0).override_failure_message(
			"%s sight height" % wid).is_true()
		var ads: Vector3 = definition.viewmodel_ads_position
		assert_float(ads.x).override_failure_message(
			"%s ads.x on bore" % wid).is_equal_approx(-muzzle.position.x, 0.001)
		assert_float(ads.y).override_failure_message(
			"%s ads.y on sights" % wid).is_equal_approx(
			-(muzzle.position.y + sight_h), 0.001)


func test_rtv_task6_pivot_matches_measured_grip() -> void:
	for wid: StringName in _rtv_ids():
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		var viewmodel: Node3D = _rtv_task6_viewmodel(definition)
		var grip: Vector3 = _rtv_task6_grip(viewmodel)
		assert_bool(grip.x < 100.0).override_failure_message(
			"%s grip bone" % wid).is_true()
		# The data is stored at 0.1 mm (Python round vs snappedf can differ
		# by one unit at a halfway value): compare well inside the 1 mm budget.
		assert_bool(definition.viewmodel_pivot.distance_to(grip) < 0.0002) \
			.override_failure_message(
			"%s pivot at grip" % wid).is_true()


func test_rtv_task6_suppressed_mirrors_base_offsets() -> void:
	for wid: StringName in _rtv_ids():
		var path: String = "%s/%s_suppressed.tres" % [DEFINITIONS_DIR, wid]
		if not ResourceLoader.exists(path):
			continue
		var base := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		var variant := load(path) as WeaponDefinition
		assert_vector(variant.viewmodel_hip_position).override_failure_message(
			"%s suppressed hip" % wid).is_equal(base.viewmodel_hip_position)
		assert_vector(variant.viewmodel_ads_position).override_failure_message(
			"%s suppressed ads" % wid).is_equal(base.viewmodel_ads_position)
		assert_vector(variant.viewmodel_pivot).override_failure_message(
			"%s suppressed pivot" % wid).is_equal(base.viewmodel_pivot)


func test_rtv_task6_class_feel_ordering() -> void:
	var pistol := load("%s/rtv_glock17.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var rifle := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var heavy := load("%s/rtv_mosin.tres" % DEFINITIONS_DIR) as WeaponDefinition
	assert_float(pistol.ads_time).is_less(rifle.ads_time)
	assert_float(rifle.ads_time).is_less(heavy.ads_time)
	assert_float(pistol.sway_ads_mult).is_greater(heavy.sway_ads_mult)
	assert_float(heavy.bob_vertical_m).is_greater(pistol.bob_vertical_m)
	assert_float(heavy.bob_sprint_tilt_deg).is_greater(pistol.bob_sprint_tilt_deg)
	for wid: StringName in _rtv_ids():
		var definition := load("%s/%s.tres" % [DEFINITIONS_DIR, wid]) as WeaponDefinition
		# The kick spring stays on the M1-tuned values across the arsenal.
		assert_float(definition.recoil_spring_hz).override_failure_message(
			"%s spring hz" % wid).is_equal_approx(4.5, 0.0001)
		assert_float(definition.recoil_spring_damping).override_failure_message(
			"%s spring damping" % wid).is_equal_approx(0.42, 0.0001)


func test_rtv_task6_landing_impulse_reaches_the_viewmodel() -> void:
	var body := auto_free(PlayerBody.new()) as PlayerBody
	assert_float(body.consume_landing_impulse()).is_equal(0.0)
	body.landing_impulse_m = 0.05
	assert_float(body.consume_landing_impulse()).is_equal_approx(0.05, 0.0001)
	assert_float(body.consume_landing_impulse()).is_equal(0.0)
	var definition := load("%s/rtv_ak12.tres" % DEFINITIONS_DIR) as WeaponDefinition
	var weapon := auto_free(Weapon.new()) as Weapon
	weapon.definition = definition
	add_child(weapon)
	weapon.add_landing_dip(0.05)
	assert_float(float(weapon.get("_landing_dip"))).is_equal_approx(0.05, 0.0001)
	weapon.add_landing_dip(1.0)
	assert_float(float(weapon.get("_landing_dip"))).is_equal_approx(0.2, 0.0001)


func test_rtv_task6_debug_console_parses_commands() -> void:
	var give: Array = DebugConsole.parse_command("debug_give_rtv rtv_mosin")
	assert_str(String(give[0])).is_equal("debug_give_rtv")
	assert_str(String(give[1])).is_equal("rtv_mosin")
	var bare: Array = DebugConsole.parse_command("debug_give_rtv")
	assert_str(String(bare[0])).is_equal("debug_give_rtv")
	assert_str(String(bare[1])).is_equal("")
	var help: Array = DebugConsole.parse_command("help")
	assert_str(String(help[0])).is_equal("help")
	var empty: Array = DebugConsole.parse_command("   ")
	assert_str(String(empty[0])).is_equal("")


func test_rtv_task6_debug_give_adds_and_selects_slot() -> void:
	var player := auto_free(PLAYER_SCENE.instantiate()) as Player
	add_child(player)
	for i: int in 5:
		await get_tree().physics_frame
	var before: int = player.loadout.size()
	assert_bool(player.debug_give_weapon("rtv_mosin")).is_true()
	assert_int(player.loadout.size()).is_equal(before + 1)
	assert_str(String(player.weapon.base_id)).is_equal("rtv_mosin")
	assert_bool(player.debug_give_weapon("not_a_gun")).is_false()
	assert_int(player.loadout.size()).is_equal(before + 1)
	# An id that is already carried just selects that slot.
	assert_bool(player.debug_give_weapon("rtv_mosin")).is_true()
	assert_int(player.loadout.size()).is_equal(before + 1)
	assert_str(String(player.weapon.base_id)).is_equal("rtv_mosin")
