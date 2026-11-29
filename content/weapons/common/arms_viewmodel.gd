class_name ArmsViewmodel
extends Node3D
## RTV-matched viewmodel base: uses RTV's Standard.gdshader + TX textures, not StandardMaterial3D.
## Pre-existing IGI fps_arms removed — arms are now baked in the viewmodel glb (RTV MS_M4A1_Animated.glb, 13 clips).
## Mesh → texture → shader matched to RTV: gun → TX_M4A1_AL/NR via Standard.shader, arms → TX_Jacket/TX_Gloves via same shader.
const VIEWMODEL_LAYER: int = 1 << 18
const FACING := Basis(Vector3.UP, PI)
# RTV arms textures (copied from rtv_full/Items/Clothing/...)
const SLEEVE_ALBEDO: Texture2D = preload("res://content/weapons/common/textures/TX_Jacket_M62_Sleeves_AL.png")
const SLEEVE_NORMAL: Texture2D = preload("res://content/weapons/common/textures/TX_Jacket_M62_Sleeves_NR.png")
const GLOVE_ALBEDO: Texture2D = preload("res://content/weapons/common/textures/TX_Gloves_Leather_AL.png")
const GLOVE_NORMAL: Texture2D = preload("res://content/weapons/common/textures/TX_Gloves_Leather_NR.png")

var model_path: String
var gun_albedo: Texture2D
var gun_normal: Texture2D
var sights_albedo: Texture2D
var sights_normal: Texture2D
var idle_clip: StringName
var muzzle_position: Vector3

var animation_player: AnimationPlayer
var _idle_modifier: IdleSteadyModifier
var _base_idle_speed: float = 1.0
var skeleton: Skeleton3D
var _model: Node3D

func _ready() -> void:
	var model: Node3D = (load(model_path) as PackedScene).instantiate() as Node3D
	_model = model
	model.transform = Transform3D(FACING, Vector3.ZERO)
	add_child(model)
	animation_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player and animation_player.has_animation(idle_clip):
		animation_player.get_animation(idle_clip).loop_mode = Animation.LOOP_LINEAR
		animation_player.play(idle_clip)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	var p: Node = get_parent()
	var rig: Node = p
	while rig and not rig.has_method("attach_procedural_viewmodel"):
		rig = rig.get_parent()
	if rig and rig.has_method("attach_procedural_viewmodel"):
		rig.attach_procedural_viewmodel(self)
	var StandardShader: Shader = load("res://Shaders/Standard.gdshader") as Shader
	var gun_material: ShaderMaterial = ShaderMaterial.new()
	gun_material.shader = StandardShader
	gun_material.set_shader_parameter("albedo", gun_albedo)
	gun_material.set_shader_parameter("normal", gun_normal)
	gun_material.set_shader_parameter("tint", Color(1, 1, 1, 1))
	gun_material.set_shader_parameter("metal", true)
	var sights_material: ShaderMaterial = gun_material
	if sights_albedo != null:
		sights_material = ShaderMaterial.new()
		sights_material.shader = StandardShader
		sights_material.set_shader_parameter("albedo", sights_albedo)
		sights_material.set_shader_parameter("normal", sights_normal)
		sights_material.set_shader_parameter("metal", true)
	var sleeve_material: ShaderMaterial = ShaderMaterial.new()
	sleeve_material.shader = StandardShader
	sleeve_material.set_shader_parameter("albedo", SLEEVE_ALBEDO)
	sleeve_material.set_shader_parameter("normal", SLEEVE_NORMAL)
	sleeve_material.set_shader_parameter("metal", false)
	var glove_material: ShaderMaterial = ShaderMaterial.new()
	glove_material.shader = StandardShader
	glove_material.set_shader_parameter("albedo", GLOVE_ALBEDO)
	glove_material.set_shader_parameter("normal", GLOVE_NORMAL)
	glove_material.set_shader_parameter("metal", false)
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		var mesh: GeometryInstance3D = node as GeometryInstance3D
		mesh.layers = VIEWMODEL_LAYER
		var is_arms: bool = mesh.name.begins_with("MS_Arms")
		if is_arms:
			mesh.add_to_group(&"first_person_arms")
		if not is_arms:
			mesh.material_override = sights_material if mesh.name.ends_with("Sights") else gun_material
			continue
		var arms_mesh: MeshInstance3D = mesh as MeshInstance3D
		for surface in arms_mesh.mesh.get_surface_count():
			var is_glove: bool = String(arms_mesh.mesh.surface_get_material(surface).resource_name).contains("Gloves")
			arms_mesh.set_surface_override_material(surface, glove_material if is_glove else sleeve_material)
	var muzzle := Node3D.new()
	muzzle.name = "Muzzle"
	add_child(muzzle)
	muzzle.position = muzzle_position
	# Idle breathing: add modifier to skeleton, capture idle first frame
	if skeleton:
		_idle_modifier = IdleSteadyModifier.new()
		skeleton.add_child(_idle_modifier)
		if animation_player and animation_player.has_animation(idle_clip):
			var anim: Animation = animation_player.get_animation(idle_clip)
			var skel_path: String = str(model.get_path_to(skeleton))
			_idle_modifier.capture_first_frame(skeleton, anim, skel_path)
			_base_idle_speed = animation_player.speed_scale

func play_clip(clip: StringName, speed: float = 1.0, next_idle: StringName = &"") -> void:
	if animation_player == null or not animation_player.has_animation(clip):
		return
	animation_player.play(clip, -1, speed)
	if next_idle != &"" and next_idle != clip and animation_player.has_animation(next_idle):
		animation_player.queue(next_idle)

func play_condition(cond: StringName) -> void:
	var map: Dictionary = {
		&"Reload": &"M4A1_Reload_Tactical",
		&"Reload_Empty": &"M4A1_Reload_Empty",
		&"Magazine_Attach_Empty": &"M4A1_Reload_Empty",
		&"Magazine_Attach_Tactical": &"M4A1_Reload_Tactical",
		&"Magazine_Detach": &"M4A1_Reload_Tactical",
		&"Ammo_Check": &"M4A1_Magazine_Check",
		&"Inspect_Front": &"M4A1_Inspect_Front",
		&"Inspect_Back": &"M4A1_Inspect_Back",
		&"Inspect_Idle": idle_clip,
		&"Reload_Tactical": &"M4A1_Reload_Tactical",
		&"Insert": &"M4A1_Charge",
	}
	# Glock also has Glock_17_* clips, but M4A1 viewmodel only has M4A1_* — map Glock conds to M4A1 where needed
	var clip: StringName = map.get(cond, cond)
	if animation_player and animation_player.has_animation(clip):
		animation_player.play(clip)
		if clip != idle_clip and animation_player.has_animation(idle_clip):
			animation_player.queue(idle_clip)
	elif animation_player and animation_player.has_animation(idle_clip) and cond == &"Inspect_Idle":
		animation_player.play(idle_clip)


func set_ads_steadiness(visual_aim: float, steady: float, speed_scale: float) -> void:
	# visual_aim 0=hip 1=ADS, steady 0..1 how much to damp breathing, speed_scale 0.1..1 how much to slow idle
	if _idle_modifier:
		_idle_modifier.influence = steady * visual_aim
	if animation_player and animation_player.has_animation(idle_clip):
		animation_player.speed_scale = lerpf(1.0, speed_scale, visual_aim)

func set_aim(aim_blend: float, zoom: float) -> void:
	# called by weapon.gd, not needed for RTV viewmodel (no scope picture)
	pass

func _cloth_material(albedo: Texture2D, normal: Texture2D, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = albedo
	material.normal_enabled = true
	material.normal_texture = normal
	material.roughness = roughness
	material.metallic_specular = 0.15
	return material
