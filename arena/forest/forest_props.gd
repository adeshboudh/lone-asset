class_name ForestProps
extends RefCounted
## Stones, dead wood and ferns of the forest for build_forest.gd, from the reduced scans in source/props/
## (tools/blender/reduce_forest_props.py).

const SOURCE: String = "res://arena/forest/source/props/"

## `at_5`: pieces on a hectare when the biome's `strength` is 5. `room`: metres kept free around it. `sizes`: scales it
## comes in. `sink`: part of its height that is in the ground. `solid`: exact (every face), hull (rounded off) or none.
## `ranges`: where each level of detail ends. `path`: metres from the middle of the path.
const KINDS: Array[Dictionary] = [
	{"id": "boulder_a", "picture": "rock_brown", "strength": "boulders", "at_5": 5.0, "room": 4.2, "sizes": [1.3, 1.8, 2.4],
		"sink": 0.16, "solid": "exact", "surface": &"concrete", "ranges": [35.0, 90.0, 400.0], "path": 6.5},
	{"id": "boulder_b", "picture": "rock_brown", "strength": "boulders", "at_5": 5.0, "room": 3.6, "sizes": [1.2, 1.7, 2.3],
		"sink": 0.14, "solid": "exact", "surface": &"concrete", "ranges": [35.0, 90.0, 400.0], "path": 6.0},
	{"id": "boulder_c", "picture": "rock_grey", "strength": "boulders", "at_5": 6.0, "room": 3.4, "sizes": [1.4, 2.0, 2.8],
		"sink": 0.14, "solid": "exact", "surface": &"concrete", "ranges": [35.0, 90.0, 400.0], "path": 5.5},
	{"id": "rock_a", "picture": "rock_brown", "strength": "boulders", "at_5": 16.0, "room": 0.9, "sizes": [0.25, 0.4, 0.6],
		"sink": 0.2, "solid": "hull", "surface": &"concrete", "ranges": [16.0, 40.0, 120.0], "path": 2.4},
	{"id": "rock_b", "picture": "rock_brown", "strength": "boulders", "at_5": 16.0, "room": 0.8, "sizes": [0.25, 0.4, 0.6],
		"sink": 0.2, "solid": "hull", "surface": &"concrete", "ranges": [16.0, 40.0, 120.0], "path": 2.2},
	{"id": "rock_c", "picture": "rock_grey", "strength": "boulders", "at_5": 20.0, "room": 0.9, "sizes": [0.3, 0.55, 0.8],
		"sink": 0.2, "solid": "hull", "surface": &"concrete", "ranges": [16.0, 40.0, 120.0], "path": 2.2},
	{"id": "rock_d", "picture": "rock_grey", "strength": "boulders", "at_5": 20.0, "room": 0.9, "sizes": [0.3, 0.55, 0.8],
		"sink": 0.2, "solid": "hull", "surface": &"concrete", "ranges": [16.0, 40.0, 120.0], "path": 2.2},
	{"id": "log_a", "picture": "log_a", "strength": "dead_wood", "at_5": 16.0, "room": 0.6, "sizes": [1.0, 1.4, 1.8],
		"sink": 0.2, "solid": "hull", "surface": &"wood", "ranges": [16.0, 40.0, 90.0], "path": 3.5, "length": 3.0},
	{"id": "log_b", "picture": "log_b", "strength": "dead_wood", "at_5": 12.0, "room": 1.0, "sizes": [1.0, 1.3, 1.7],
		"sink": 0.12, "solid": "hull", "surface": &"wood", "ranges": [18.0, 45.0, 120.0], "path": 5.0, "length": 4.0},
	{"id": "stump_a", "picture": "stump_a", "strength": "dead_wood", "at_5": 20.0, "room": 1.0, "sizes": [0.8, 1.0, 1.3],
		"sink": 0.1, "solid": "hull", "surface": &"wood", "ranges": [16.0, 40.0, 90.0], "path": 2.8},
	{"id": "roots", "picture": "roots", "strength": "dead_wood", "at_5": 40.0, "room": 0.0, "sizes": [0.9, 1.2, 1.5],
		"sink": 0.3, "solid": "none", "surface": &"wood", "ranges": [12.0, 34.0], "path": 1.5},
	{"id": "fern_a", "picture": "fern", "strength": "undergrowth", "at_5": 680.0, "room": 0.0, "sizes": [0.9, 1.3, 1.7],
		"sink": 0.03, "solid": "none", "surface": &"grass", "ranges": [30.0], "path": 1.6},
	{"id": "fern_b", "picture": "fern", "strength": "undergrowth", "at_5": 420.0, "room": 0.0, "sizes": [0.9, 1.2, 1.5],
		"sink": 0.03, "solid": "none", "surface": &"grass", "ranges": [26.0], "path": 1.9},
	{"id": "fern_c", "picture": "fern", "strength": "undergrowth", "at_5": 680.0, "room": 0.0, "sizes": [0.9, 1.3, 1.7],
		"sink": 0.03, "solid": "none", "surface": &"grass", "ranges": [30.0], "path": 1.6},
]


## Saves the pieces of `kind` in `dir`: scene, meshes and, when it is solid, one shape for each size.
static func make(kind: Dictionary, dir: String) -> Dictionary:
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	document.append_from_file(ProjectSettings.globalize_path(SOURCE + kind.id + ".glb"), state)
	var root: Node = document.generate_scene(state)
	var material: Material = load(dir + "m_%s.tres" % kind.picture)
	var meshes: Array[Mesh] = []
	for lod: int in (kind.ranges as Array).size():
		var part: Node = root.find_child("%s_LOD%d" % [kind.id, lod], true, false)
		var source: Mesh = (part as MeshInstance3D).mesh
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(0))
		mesh.surface_set_material(0, material)
		meshes.append(mesh)
	root.free()
	var made: Dictionary = {"height": meshes[0].get_aabb().size.y, "width": minf(meshes[0].get_aabb().size.x, meshes[0].get_aabb().size.z), "shapes": []}
	if kind.solid != "none":
		for i: int in (kind.sizes as Array).size():
			var path: String = dir + "%s_shape%d.res" % [kind.id, i]
			ResourceSaver.save(_shape(meshes[1], kind.sizes[i], kind.solid == "exact"), path, ResourceSaver.FLAG_COMPRESS)
			made.shapes.append(load(path))
	made["scene"] = ForestTrees.save_levels(kind.id, meshes, dir)
	return made


static func _shape(mesh: Mesh, size: float, exact: bool) -> Shape3D:
	var faces: PackedVector3Array = mesh.get_faces()
	for i: int in faces.size():
		faces[i] *= size
	if exact:
		var all: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
		all.set_faces(faces)
		return all
	var scaled: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	scaled.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return scaled.create_convex_shape(true, true)


static func materials(dir: String) -> void:
	for id: String in ["rock_brown", "rock_grey", "log_a", "log_b", "stump_a", "roots"]:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_texture = ForestTextures.save(_picture(id + "_color.jpg"), dir + "t_%s_albedo.res" % id)
		material.normal_enabled = true
		material.normal_texture = ForestTextures.save(_picture(id + "_normal.jpg"), dir + "t_%s_normal.res" % id)
		material.roughness = 0.92
		if id.begins_with("rock"):
			_sharpen(material, dir)
		ResourceSaver.save(material, dir + "m_%s.tres" % id)
	var mask: Image = _picture("fern_alpha.png")
	mask.convert(Image.FORMAT_L8)
	var fern: StandardMaterial3D = StandardMaterial3D.new()
	fern.albedo_texture = ForestTextures.save_cutout(ForestTextures.with_alpha(_picture("fern_color.jpg"), mask),
		dir + "t_fern.res")
	fern.albedo_color = Color(0.72, 0.78, 0.66)
	fern.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fern.alpha_scissor_threshold = 0.5
	fern.cull_mode = BaseMaterial3D.CULL_DISABLED
	fern.backlight_enabled = true
	fern.backlight = Color(0.1, 0.13, 0.05)
	fern.roughness = 0.9
	ResourceSaver.save(fern, dir + "m_fern.tres")


## The scans' own pictures are too coarse for boulders of 8 m: most of what is seen is stone in its real size,
## the same as on the steep ground.
static func _sharpen(material: StandardMaterial3D, dir: String) -> void:
	var half: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	half.fill(Color(0.75, 0.75, 0.75, 1.0))
	# Without the height in its see-through part, which would hide it, and as dark as the ground's tint makes it.
	var stone: Image = Image.load_from_file(ProjectSettings.globalize_path(ForestTrees.SOURCE + "ground_rock_color.jpg"))
	stone.adjust_bcs(0.62, 1.5, 1.1)
	material.albedo_color = Color(0.5, 0.53, 0.55)
	material.detail_enabled = true
	material.detail_mask = ImageTexture.create_from_image(half)
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	material.detail_albedo = ForestTextures.save(stone, dir + "t_stone_detail.res")
	material.detail_normal = load(dir + "t_rock_normal.res")
	material.uv2_triplanar = true
	material.uv2_world_triplanar = true
	material.uv2_scale = Vector3.ONE * 0.4


static func _picture(file: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(SOURCE + file))
