extends Node
## Developer tool: makes the guard post (guard_post.tscn) from the numbers below. Run after changing them:
##   godot --headless --path . res://arena/guard_post/build_guard_post.tscn
## Hand edits to guard_post.tscn are lost when this runs again. The ground under it is levelled by build_forest.gd.
## Positions are local: +X is east, where the player comes from; the road runs along X; the booth stands north (-Z).

const DIR: String = "res://arena/guard_post/"
const PROPS: String = "res://content/environment/props/"
const TEXTURES: String = "res://content/environment/textures/"
## Height of the level ground, printed by build_forest.gd.
const CENTER: Vector3 = Vector3(PostSite.CENTER_X, -1.978608, 35.57114)
const FLOOR: float = 0.05
const GATE_X: float = 6.5
const LAMP: Color = Color(1.0, 0.74, 0.42)
const COLD: Color = Color(0.78, 0.88, 1.0)

var _post: Node3D
var _solid: Dictionary = {}
var _materials: Dictionary = {}
## Still parts waiting to be joined into one mesh per material: [mesh, material, place, casts a shadow].
var _parts: Array[Array] = []


func _ready() -> void:
	_post = Node3D.new()
	_post.name = "GuardPost"
	_post.position = CENTER
	add_child(_post)
	for surface: StringName in [&"concrete", &"metal", &"wood", &"dirt"]:
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Solid" + String(surface).capitalize()
		body.set_meta(&"surface", surface)
		_post.add_child(body)
		_solid[surface] = body
	_make_materials()
	_ground()
	_booth(Vector3(3.0, FLOOR, -6.2))
	_gate()
	_fences()
	_shelter(Vector3(-5.0, FLOOR, -10.5))
	_clutter()
	_lamps()
	_light_levels()
	_join()
	_people()
	await get_tree().physics_frame
	_navigation()
	for child: Node in _post.get_children():
		_own(child)
	var packed: PackedScene = PackedScene.new()
	packed.pack(_post)
	print("Guard post saved: ", error_string(ResourceSaver.save(packed, DIR + "guard_post.tscn")))
	get_tree().quit()


# --- Materials ----------------------------------------------------------------------------------------

func _make_materials() -> void:
	var puddles: NoiseTexture2D = NoiseTexture2D.new()
	puddles.width = 256
	puddles.height = 256
	puddles.seamless = true
	puddles.noise = FastNoiseLite.new()
	(puddles.noise as FastNoiseLite).frequency = 0.012
	(puddles.noise as FastNoiseLite).seed = 5
	var ground: ShaderMaterial = ShaderMaterial.new()
	ground.shader = load(DIR + "wet_ground.gdshader")
	ground.set_shader_parameter(&"albedo_texture", load(TEXTURES + "t_floor_worn_albedo.jpg"))
	ground.set_shader_parameter(&"normal_texture", load(TEXTURES + "t_floor_worn_normal.jpg"))
	ground.set_shader_parameter(&"rough_texture", load(TEXTURES + "t_floor_worn_rough.jpg"))
	ground.set_shader_parameter(&"puddle_noise", puddles)
	_materials.ground = ground
	_materials.concrete = _textured("t_wall_shuttered", Color(0.5, 0.52, 0.53), 0.7, 3.0)
	_materials.inside = _textured("t_wall_plaster", Color(0.5, 0.55, 0.47), 0.9, 3.0)
	_materials.barrier = _textured("t_wall_shuttered", Color(0.62, 0.62, 0.6), 0.6, 2.0)
	_materials.steel = _plain(Color(0.16, 0.17, 0.18), 0.45, 0.7)
	_materials.rust = _plain(Color(0.2, 0.12, 0.075), 0.7, 0.4)
	_materials.green = _plain(Color(0.09, 0.12, 0.085), 0.4, 0.3)
	_materials.red = _plain(Color(0.42, 0.03, 0.025), 0.35, 0.0)
	_materials.white = _plain(Color(0.62, 0.62, 0.6), 0.35, 0.0)
	_materials.sack = _textured("t_wall_plaster", Color(0.3, 0.26, 0.18), 0.95, 0.7)
	var glass: StandardMaterial3D = _plain(Color(0.35, 0.42, 0.42, 0.16), 0.04, 0.0)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials.glass = glass
	_materials.lamp = _glowing(LAMP, 9.0)
	_materials.cold = _glowing(COLD, 12.0)
	_materials.screen = _glowing(Color(0.25, 0.75, 0.55), 1.4)
	_materials.beacon = _glowing(Color(1.0, 0.05, 0.03), 5.0)


func _textured(texture: String, tint: Color, roughness: float, tile_m: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = load(TEXTURES + texture + "_albedo.jpg")
	material.normal_enabled = true
	material.normal_texture = load(TEXTURES + texture + "_normal.jpg")
	material.roughness = roughness
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE / tile_m
	return material


func _plain(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _glowing(color: Color, energy: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = _plain(color, 0.5, 0.0)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


# --- Building blocks ----------------------------------------------------------------------------------

func _mesh(mesh: Mesh, material: String, at: Transform3D, shadow: bool = true) -> void:
	_parts.append([mesh, material, at, shadow])


## One mesh per material keeps the number of draw calls, also for every lamp's shadow, small.
func _join() -> void:
	var tools: Dictionary = {}
	for part: Array in _parts:
		var key: Array = [part[1], part[3]]
		if not tools.has(key):
			tools[key] = SurfaceTool.new()
			(tools[key] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		(tools[key] as SurfaceTool).append_from(part[0], 0, part[2])
	for key: Array in tools:
		var joined: MeshInstance3D = MeshInstance3D.new()
		joined.name = "Parts%s%s" % [String(key[0]).capitalize(), "" if key[1] else "NoShadow"]
		joined.mesh = (tools[key] as SurfaceTool).commit()
		joined.mesh.surface_set_material(0, _materials[key[0]])
		if not key[1]:
			joined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_post.add_child(joined)


func _shape(shape: Shape3D, surface: StringName, at: Transform3D) -> void:
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.transform = at
	(_solid[surface] as Node).add_child(collision, true)


## A box standing at `at` (its centre). `surface` &"" makes it decoration without collision.
func _box(size: Vector3, material: String, at: Vector3, surface: StringName = &"", turn: Vector3 = Vector3.ZERO,
		shadow: bool = true) -> void:
	var place: Transform3D = Transform3D(Basis.from_euler(turn), at)
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	if surface != &"":
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		_shape(shape, surface, place)
	_mesh(mesh, material, place, shadow)


func _tube(from: Vector3, to: Vector3, radius: float, material: String, surface: StringName = &"") -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 10
	mesh.rings = 1
	var place: Transform3D = Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), (from + to) * 0.5)
	_mesh(mesh, material, place, radius > 0.015)
	if surface != &"":
		var shape: CylinderShape3D = CylinderShape3D.new()
		shape.radius = radius
		shape.height = mesh.height
		_shape(shape, surface, place)


func _prop(path: String, at: Vector3, yaw_deg: float = 0.0) -> void:
	var prop: Node3D = (load(PROPS + path + ".tscn") as PackedScene).instantiate()
	prop.position = at
	prop.rotation_degrees.y = yaw_deg
	_post.add_child(prop, true)


## A wall with one opening, lying along local X. `opening` = Rect2(left, bottom, width, height) from the wall's centre.
func _wall(length: float, height: float, middle: Vector3, yaw: float, opening: Rect2, outer: float) -> void:
	var turn: Basis = Basis(Vector3.UP, yaw)
	var left: float = opening.position.x + length * 0.5
	var right: float = length - left - opening.size.x
	var parts: Array[Rect2] = [Rect2(-length * 0.5, 0.0, left, height), Rect2(length * 0.5 - right, 0.0, right, height),
		Rect2(opening.position.x, 0.0, opening.size.x, opening.position.y),
		Rect2(opening.position.x, opening.end.y, opening.size.x, height - opening.end.y)]
	for part: Rect2 in parts:
		if part.size.x <= 0.01 or part.size.y <= 0.01:
			continue
		var center: Vector3 = Vector3(part.get_center().x, part.get_center().y, 0.0)
		_box(Vector3(part.size.x, part.size.y, 0.16), "concrete", middle + turn * center, &"concrete", Vector3(0.0, yaw, 0.0))
		# Painted plaster on the inside.
		_box(Vector3(part.size.x, part.size.y, 0.02), "inside", middle + turn * (center + Vector3(0.0, 0.0, -0.09 * outer)), &"",
			Vector3(0.0, yaw, 0.0))


# --- Places -------------------------------------------------------------------------------------------

func _ground() -> void:
	_box(Vector3(30.0, 0.4, 7.0), "ground", Vector3(0.0, FLOOR - 0.2, 0.0), &"concrete")
	_box(Vector3(14.0, 0.4, 11.0), "ground", Vector3(-1.0, FLOOR - 0.2, -9.0), &"concrete")
	for i: int in 5:
		_box(Vector3(1.6, 0.012, 0.14), "white", Vector3(-12.0 + i * 3.6, FLOOR + 0.004, 0.0), &"", Vector3.ZERO, false)


func _booth(at: Vector3) -> void:
	var height: float = 2.7
	_wall(3.6, height, at + Vector3(0.0, 0.0, 1.5), 0.0, Rect2(-1.2, 1.0, 2.4, 1.1), 1.0)
	_wall(3.0, height, at + Vector3(1.8, 0.0, 0.0), PI * 0.5, Rect2(-1.0, 1.0, 2.0, 1.1), 1.0)
	_wall(3.6, height, at + Vector3(0.0, 0.0, -1.5), PI, Rect2(0.0, 0.0, 0.0, 0.0), 1.0)
	_wall(3.0, height, at + Vector3(-1.8, 0.0, 0.0), -PI * 0.5, Rect2(-0.9, 0.0, 1.2, 2.15), 1.0)
	_box(Vector3(4.6, 0.2, 4.0), "concrete", at + Vector3(0.1, height + 0.1, 0.1), &"concrete")
	_box(Vector3(4.66, 0.07, 4.06), "steel", at + Vector3(0.1, height + 0.2, 0.1))
	_box(Vector3(2.4, 1.1, 0.02), "glass", at + Vector3(0.0, 1.55, 1.5), &"", Vector3.ZERO, false)
	_box(Vector3(0.02, 1.1, 2.0), "glass", at + Vector3(1.8, 1.55, 0.0), &"", Vector3.ZERO, false)
	for x: float in [-1.2, 0.0, 1.2]:
		_box(Vector3(0.06, 1.1, 0.1), "steel", at + Vector3(x, 1.55, 1.5))
	for z: float in [-1.0, 0.0, 1.0]:
		_box(Vector3(0.1, 1.1, 0.06), "steel", at + Vector3(1.8, 1.55, z))
	_box(Vector3(2.6, 0.06, 0.3), "steel", at + Vector3(0.0, 0.98, 1.55))
	_box(Vector3(0.3, 0.06, 2.2), "steel", at + Vector3(1.85, 0.98, 0.0))
	var desk: Node3D = (load(PROPS + "sm_desk.glb") as PackedScene).instantiate()
	desk.position = at + Vector3(1.2, 0.0, 0.0)
	desk.rotation_degrees.y = -90.0
	_post.add_child(desk, true)
	_box(Vector3(0.06, 0.34, 0.5), "steel", at + Vector3(1.38, 0.98, 0.25), &"", Vector3(0.0, 0.0, -0.12))
	_box(Vector3(0.01, 0.29, 0.44), "screen", at + Vector3(1.345, 0.98, 0.25), &"", Vector3(0.0, 0.0, -0.12))
	_box(Vector3(0.22, 0.16, 0.3), "green", at + Vector3(1.3, 0.83, -0.4))
	_tube(at + Vector3(1.3, 0.9, -0.5), at + Vector3(1.3, 1.45, -0.52), 0.006, "steel")
	_box(Vector3(0.14, 0.05, 1.1), "lamp", at + Vector3(0.0, height - 0.04, 0.0), &"", Vector3.ZERO, false)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "BoothLight"
	light.position = at + Vector3(0.0, height - 0.45, 0.0)
	light.light_color = LAMP
	light.light_energy = 2.4
	light.omni_range = 7.0
	light.light_volumetric_fog_energy = 0.5
	light.shadow_enabled = true
	light.add_to_group(NightMood.LAMPS, true)
	_fade(light)
	_post.add_child(light)
	# Roof: antenna, vent and warning light.
	_box(Vector3(0.7, 0.45, 0.6), "steel", at + Vector3(-1.0, height + 0.42, -0.7))
	_tube(at + Vector3(-1.6, height + 0.2, 1.0), at + Vector3(-1.6, height + 3.4, 1.0), 0.02, "steel")
	_box(Vector3(0.07, 0.1, 0.07), "beacon", at + Vector3(-1.6, height + 3.45, 1.0))
	_dry(at + Vector3(0.1, height * 0.5, 0.1), Vector3(4.6, height + 0.4, 4.0))


func _gate() -> void:
	# Post and counterweight, then a striped pole across the road. There is room to walk past its end.
	_box(Vector3(0.42, 1.15, 0.42), "steel", Vector3(GATE_X, FLOOR + 0.575, -3.0), &"metal")
	_box(Vector3(0.36, 0.42, 0.7), "rust", Vector3(GATE_X, FLOOR + 1.05, -3.7), &"metal")
	for i: int in 9:
		_box(Vector3(0.09, 0.13, 0.6), "red" if i % 2 == 0 else "white", Vector3(GATE_X, FLOOR + 1.05, -2.5 + i * 0.6))
	var pole: BoxShape3D = BoxShape3D.new()
	pole.size = Vector3(0.12, 0.2, 5.4)
	_shape(pole, &"metal", Transform3D(Basis.IDENTITY, Vector3(GATE_X, FLOOR + 1.05, -0.1)))
	_tube(Vector3(GATE_X, FLOOR, 2.4), Vector3(GATE_X, FLOOR + 1.0, 2.4), 0.04, "steel")
	var sign_mesh: CylinderMesh = CylinderMesh.new()
	sign_mesh.top_radius = 0.36
	sign_mesh.bottom_radius = 0.36
	sign_mesh.height = 0.02
	sign_mesh.radial_segments = 8
	sign_mesh.rings = 1
	_mesh(sign_mesh, "red", Transform3D(Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, PI / 8.0), Vector3(GATE_X + 0.08, FLOOR + 1.05, -0.1)))
	var word: Label3D = Label3D.new()
	word.name = "SignText"
	word.text = "STOP"
	word.shaded = true
	word.font_size = 64
	word.pixel_size = 0.0036
	word.outline_size = 0
	word.position = Vector3(GATE_X + 0.095, FLOOR + 1.05, -0.1)
	word.rotation_degrees.y = 90.0
	_post.add_child(word)
	_barrier(Vector3(10.0, FLOOR, 1.9), 8.0)
	_barrier(Vector3(13.2, FLOOR, -1.9), -6.0)
	_barrier(Vector3(-11.5, FLOOR, 2.0), 0.0)
	_sandbags(Vector3(4.6, FLOOR, 3.0), 90.0, 6)
	_sandbags(Vector3(6.0, FLOOR, 4.9), 0.0, 5)


## A concrete road barrier, 2.4 m long, lying across the road.
func _barrier(at: Vector3, yaw_deg: float) -> void:
	var profile: PackedVector2Array = [Vector2(-0.32, 0.0), Vector2(-0.32, 0.12), Vector2(-0.16, 0.38), Vector2(-0.1, 0.95),
		Vector2(0.1, 0.95), Vector2(0.16, 0.38), Vector2(0.32, 0.12), Vector2(0.32, 0.0)]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var half: float = 1.2
	for i: int in profile.size():
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[(i + 1) % profile.size()]
		var quad: Array[Vector3] = [Vector3(a.x, a.y, -half), Vector3(b.x, b.y, -half), Vector3(b.x, b.y, half), Vector3(a.x, a.y, half)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(quad[k])
	for i: int in range(1, profile.size() - 1):
		for end: float in [-half, half]:
			var fan: Array[Vector2] = [profile[0], profile[i], profile[i + 1]]
			if end < 0.0:
				fan.reverse()
			for p: Vector2 in fan:
				tool.add_vertex(Vector3(p.x, p.y, end))
	tool.generate_normals()
	var place: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), at)
	_mesh(tool.commit(), "barrier", place)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.4, 0.95, half * 2.0)
	_shape(shape, &"concrete", place.translated_local(Vector3(0.0, 0.475, 0.0)))


## Three rows of sandbags along local X.
func _sandbags(at: Vector3, yaw_deg: float, count: int) -> void:
	var bag: CapsuleMesh = CapsuleMesh.new()
	bag.radius = 0.17
	bag.height = 0.6
	bag.radial_segments = 14
	bag.rings = 4
	var pile: MultiMesh = MultiMesh.new()
	pile.transform_format = MultiMesh.TRANSFORM_3D
	pile.mesh = bag
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(at.x * 100.0)
	var places: Array[Transform3D] = []
	for row: int in 4:
		for i: int in count - row % 2:
			var x: float = (i - (count - 1) * 0.5 + (row % 2) * 0.5) * 0.54
			var turn: Basis = Basis.from_euler(Vector3(0.0, rng.randf_range(-0.12, 0.12), PI * 0.5 + rng.randf_range(-0.05, 0.05)))
			places.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.72, 1.25)) * turn, Vector3(x, 0.115 + row * 0.215, rng.randf_range(-0.03, 0.03))))
	pile.instance_count = places.size()
	for i: int in places.size():
		pile.set_instance_transform(i, places[i])
	var place: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), at)
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "Sandbags"
	node.multimesh = pile
	node.material_override = _materials.sack
	node.transform = place
	_post.add_child(node, true)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(count * 0.54, 0.86, 0.42)
	_shape(shape, &"dirt", place.translated_local(Vector3(0.0, 0.43, 0.0)))


func _fences() -> void:
	var step: float = 3.1
	for i: int in 3:
		_prop("fence/sm_wall_fence_straight", Vector3(GATE_X, 0.0, -5.6 - i * step), 90.0)
	for i: int in 3:
		_prop("fence/sm_wall_fence_straight", Vector3(GATE_X, 0.0, 6.6 + i * step), 90.0)
	for i: int in 5:
		_prop("fence/sm_wall_fence_straight", Vector3(GATE_X - step * 0.5 - i * step, 0.0, -14.9), 0.0)


## An open shed: posts, a sloped sheet roof and stores under it.
func _shelter(at: Vector3) -> void:
	for x: float in [-2.6, 2.6]:
		_tube(at + Vector3(x, 0.0, 1.6), at + Vector3(x, 2.75, 1.6), 0.06, "steel", &"metal")
		_tube(at + Vector3(x, 0.0, -1.6), at + Vector3(x, 2.35, -1.6), 0.06, "steel", &"metal")
	_box(Vector3(6.0, 0.05, 4.2), "rust", at + Vector3(0.0, 2.6, 0.0), &"metal", Vector3(-0.125, 0.0, 0.0))
	for i: int in 24:
		_box(Vector3(0.05, 0.05, 4.2), "rust", at + Vector3(-2.88 + i * 0.25, 2.64, 0.0), &"", Vector3(-0.125, 0.0, 0.0))
	_prop("city/sm_pallet", at + Vector3(-1.4, 0.0, -0.4), 4.0)
	_prop("city/sm_crate_tarp_1", at + Vector3(-1.9, 0.136, -0.6), 3.0)
	_prop("city/sm_crate_tarp_2", at + Vector3(-0.85, 0.136, -0.5), -7.0)
	_prop("city/sm_crate_tarp_4", at + Vector3(-1.4, 1.03, -0.55), 24.0)
	_prop("city/sm_crate_tarp_3", at + Vector3(0.6, 0.0, -0.9), 12.0)
	for spot: Vector3 in [Vector3(1.7, 0.0, -0.9), Vector3(2.15, 0.0, -0.35), Vector3(1.45, 0.0, -0.2)]:
		_drum(at + spot, "green" if spot.x < 2.0 else "rust")
	_dry(at + Vector3(0.0, 1.3, 0.0), Vector3(6.0, 2.6, 4.2))


func _drum(at: Vector3, material: String) -> void:
	_tube(at, at + Vector3.UP * 0.88, 0.285, material, &"metal")
	for y: float in [0.02, 0.3, 0.59, 0.86]:
		_tube(at + Vector3.UP * (y - 0.015), at + Vector3.UP * (y + 0.02), 0.298, material)


func _clutter() -> void:
	_prop("city/sm_dumpster", Vector3(-7.0, FLOOR, -5.4), 90.0)
	_prop("city/sm_trash_can_large", Vector3(0.6, FLOOR, -4.4), 0.0)
	_prop("city/sm_pallet", Vector3(-1.2, FLOOR, -13.4), 82.0)
	_drum(Vector3(5.4, FLOOR, -8.6), "rust")
	_drum(Vector3(5.5, FLOOR, -9.3), "green")


# --- Light --------------------------------------------------------------------------------------------

func _lamps() -> void:
	# Beside the gate, over the road; at the west end; over the yard.
	_mast(Vector3(7.6, 0.0, -4.4), Vector3(0.0, 0.0, 1.0), 6.2, 2.2, LAMP, "lamp", 11.0, true)
	_mast(Vector3(-10.0, 0.0, 4.3), Vector3(0.0, 0.0, -1.0), 6.2, 2.2, LAMP, "lamp", 9.0, true)
	_mast(Vector3(-0.6, 0.0, -14.2), Vector3(0.0, 0.0, 1.0), 5.4, 1.4, COLD, "cold", 5.0, false)
	# A floodlight on the booth's roof looks down the road at whoever comes.
	var eye: Vector3 = Vector3(5.0, FLOOR + 3.25, -4.6)
	var aim: Vector3 = Vector3(24.0, 0.0, 1.0)
	_tube(eye - Vector3.UP * 0.4, eye, 0.04, "steel")
	var place: Transform3D = Transform3D(Basis.IDENTITY, eye).looking_at(aim)
	var facing: Vector3 = place.basis.get_euler()
	_box(Vector3(0.5, 0.34, 0.2), "steel", eye, &"", facing, false)
	_box(Vector3(0.44, 0.28, 0.02), "cold", place * Vector3(0.0, 0.0, -0.11), &"", facing, false)
	_spot("Floodlight", place.translated_local(Vector3(0.0, 0.0, -0.2)), COLD, 14.0, 32.0, 30.0, 1.1, true)
	# Power lines between the masts and the booth, hanging a little.
	_cable(Vector3(7.6, 6.0, -4.4), Vector3(1.4, 3.4, -5.2))
	_cable(Vector3(7.6, 6.1, -4.4), Vector3(-10.0, 6.1, 4.3))
	_cable(Vector3(1.4, 3.4, -7.4), Vector3(-0.6, 5.3, -14.2))


func _mast(foot: Vector3, arm: Vector3, height: float, reach: float, color: Color, glow: String, energy: float, shadow: bool) -> void:
	var top: Vector3 = foot + Vector3.UP * height
	_tube(foot, top, 0.075, "steel", &"metal")
	_box(Vector3(0.4, 0.25, 0.4), "barrier", foot + Vector3.UP * 0.1, &"concrete")
	var tip: Vector3 = top + arm * reach + Vector3.UP * 0.25
	_tube(top - Vector3.UP * 0.05, tip, 0.04, "steel")
	var yaw: float = atan2(arm.x, arm.z)
	_box(Vector3(0.26, 0.12, 0.6), "steel", tip, &"", Vector3(0.0, yaw, 0.0))
	_box(Vector3(0.2, 0.04, 0.5), glow, tip - Vector3.UP * 0.07, &"", Vector3(0.0, yaw, 0.0), false)
	_spot("Lamp", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), tip - Vector3.UP * 0.12), color, energy, 13.0, 62.0, 1.6, shadow)


func _spot(node_name: String, at: Transform3D, color: Color, energy: float, reach: float, angle: float, fog: float, shadow: bool) -> void:
	var light: SpotLight3D = SpotLight3D.new()
	light.name = node_name
	light.transform = at
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_attenuation = 0.9
	light.spot_angle_attenuation = 0.7
	light.light_volumetric_fog_energy = fog
	light.light_size = 0.05
	light.shadow_enabled = shadow
	if shadow:
		light.add_to_group(NightMood.LAMPS, true)
	light.shadow_bias = 0.04
	_fade(light)
	_post.add_child(light, true)


func _fade(light: Light3D) -> void:
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_shadow = 38.0
	light.distance_fade_length = 15.0


func _cable(from: Vector3, to: Vector3) -> void:
	var before: Vector3 = from
	for i: int in range(1, 9):
		var t: float = i / 8.0
		var point: Vector3 = from.lerp(to, t) + Vector3.DOWN * 4.0 * t * (1.0 - t) * from.distance_to(to) * 0.045
		_tube(before, point, 0.011, "steel")
		before = point


## Keeps the rain out from under a roof.
func _dry(center: Vector3, size: Vector3) -> void:
	var roof: GPUParticlesCollisionBox3D = GPUParticlesCollisionBox3D.new()
	roof.position = center
	roof.size = size
	_post.add_child(roof, true)


## What guards can see by: the stealth system reads these boxes, not the lamps.
func _light_levels() -> void:
	for box: Array in [
		["Dusk", 0.35, 1, Vector3(33.0, 0.0, -35.0), Vector3(14.0, 80.0, 250.0)],
		["Night", 0.12, 1, Vector3(-73.0, 0.0, -35.0), Vector3(198.0, 80.0, 250.0)],
		["GateLight", 1.0, 2, Vector3(9.0, 2.0, 0.0), Vector3(13.0, 5.0, 7.5)],
		["WestLight", 0.85, 2, Vector3(-10.0, 2.0, 0.6), Vector3(9.0, 5.0, 8.5)],
		["RoadBetween", 0.45, 2, Vector3(-1.5, 2.0, 0.0), Vector3(8.0, 5.0, 7.0)],
		["YardLight", 0.7, 2, Vector3(-0.6, 2.0, -11.0), Vector3(8.0, 5.0, 7.0)],
		["Booth", 0.9, 3, Vector3(3.0, 1.4, -6.2), Vector3(3.6, 2.8, 3.0)],
		["UnderShelter", 0.2, 3, Vector3(-5.0, 1.3, -11.0), Vector3(5.8, 2.6, 3.2)],
	]:
		var volume: LightVolume = LightVolume.new()
		volume.name = box[0]
		volume.light_level = box[1]
		volume.light_priority = box[2]
		volume.position = box[3]
		volume.size = box[4]
		_post.add_child(volume)


# --- Guards -------------------------------------------------------------------------------------------

func _people() -> void:
	var people: Node3D = Node3D.new()
	people.name = "People"
	_post.add_child(people)
	_guard(people, "Sentry", &"post_sentry", PatrolSequence.Mode.LOOP, [
		[Vector3(4.9, FLOOR, 0.9), 14.0, -90.0], [Vector3(3.4, FLOOR, -2.6), 7.0, -60.0]])
	_guard(people, "Walker", &"post_walker", PatrolSequence.Mode.LOOP, [
		[Vector3(-11.0, FLOOR, -0.6), 5.0, 90.0], [Vector3(-3.6, FLOOR, -6.4), 3.0, 0.0],
		[Vector3(1.6, FLOOR, -11.6), 6.0, 20.0], [Vector3(-2.2, FLOOR, -3.2), 2.0, 180.0]])


func _guard(people: Node3D, title: String, id: StringName, mode: PatrolSequence.Mode, stops: Array) -> void:
	var route: PatrolRoute = PatrolRoute.new()
	route.name = title + "Route"
	route.mode = mode
	people.add_child(route)
	for stop: Array in stops:
		var point: PatrolPoint = PatrolPoint.new()
		point.name = "P%d" % (route.get_child_count() + 1)
		point.position = stop[0]
		point.wait_time = stop[1]
		point.use_look_direction = true
		point.look_yaw_deg = stop[2]
		route.add_child(point)
	var guard: Guard = (load("res://game/ai/guard/soldier/guard_soldier.tscn") as PackedScene).instantiate()
	guard.name = title
	guard.guard_id = id
	guard.patrol_route = route
	guard.position = stops[0][0]
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	people.add_child(guard)


## Same body as the course's navigation mesh (arena/bake_navmesh.gd), so the same guards fit.
func _navigation() -> void:
	var navmesh: NavigationMesh = NavigationMesh.new()
	navmesh.agent_radius = 0.3
	navmesh.agent_height = 1.85
	navmesh.agent_max_climb = 0.35
	navmesh.agent_max_slope = 40.0
	navmesh.cell_size = 0.25
	navmesh.cell_height = 0.25
	navmesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	navmesh.filter_baking_aabb = AABB(Vector3(-15.0, -1.0, -15.0), Vector3(30.0, 3.4, 30.0))
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.name = "Navigation"
	_post.add_child(region)
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(navmesh, source, _post)
	var corners: Array[Vector3] = [Vector3(-15.0, 0.0, -15.0), Vector3(15.0, 0.0, -15.0), Vector3(15.0, 0.0, 15.0), Vector3(-15.0, 0.0, 15.0)]
	var plain: PackedVector3Array = [corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]]
	source.add_faces(plain, Transform3D.IDENTITY)
	NavigationServer3D.bake_from_source_geometry_data(navmesh, source)
	print("Navigation polygons ", navmesh.get_polygon_count())
	ResourceSaver.save(navmesh, DIR + "guard_post_navmesh.tres")
	navmesh.take_over_path(DIR + "guard_post_navmesh.tres")
	region.navigation_mesh = navmesh


func _own(node: Node) -> void:
	node.owner = _post
	if node is Guard:
		node.process_mode = Node.PROCESS_MODE_INHERIT
	# Parts that scripts add when the game runs are not saved.
	if node is LightVolume or node is PatrolPoint or not node.scene_file_path.is_empty():
		return
	for child: Node in node.get_children():
		_own(child)
