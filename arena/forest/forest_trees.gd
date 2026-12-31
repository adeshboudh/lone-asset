class_name ForestTrees
extends RefCounted
## Makes the firs of the forest for build_forest.gd: trunk and limbs from Cosmo Tree Gen, and on every limb a bent
## card with the picture of a whole fir branch. Each tree has a near mesh, a middle mesh and a flat picture for far away.

const COSMO: String = "res://addons/cosmo_tree_gen/core/"
const IMPOSTOR: GDScript = preload(COSMO + "impostor_gen.gd")
const TRUNK: GDScript = preload(COSMO + "trunk_gen.gd")
const LIMBS: GDScript = preload(COSMO + "branch_gen.gd")
const MESHES: GDScript = preload(COSMO + "mesh_utils.gd")
const LEAVES: Shader = preload("res://arena/forest/needles.gdshader")
const SOURCE: String = "res://arena/forest/source/"
## One repeat of the bark picture covers this many metres.
const BARK_M: float = 1.6

## The shape of each kind. Limb lengths are parts of the tree's height; `crown` is where the needles begin;
## `ranges` are the distances at which the near mesh, the middle mesh and the flat picture end.
const KINDS: Dictionary = {
	ForestRules.Kind.GIANT: {"id": "fir_giant", "seed": 11, "height": 27.0, "radius": 0.44, "crown": 0.27, "limbs": 130,
		"length": 0.165, "stubs": 16, "droop": -0.42, "quality": 2, "ranges": [30.0, 80.0, 420.0]},
	ForestRules.Kind.GROWN: {"id": "fir_grown", "seed": 3, "height": 15.0, "radius": 0.23, "crown": 0.13, "limbs": 104,
		"length": 0.2, "stubs": 5, "droop": -0.36, "quality": 1, "ranges": [24.0, 60.0, 340.0]},
	ForestRules.Kind.DEAD: {"id": "fir_dead", "seed": 6, "height": 13.0, "radius": 0.2, "crown": 1.0, "limbs": 0,
		"length": 0.13, "stubs": 44, "droop": -0.3, "quality": 1, "ranges": [24.0, 60.0, 300.0]},
	ForestRules.Kind.YOUNG: {"id": "fir_young", "seed": 8, "height": 4.2, "radius": 0.055, "crown": 0.05, "limbs": 60,
		"length": 0.3, "stubs": 0, "droop": -0.1, "quality": 1, "ranges": [16.0, 40.0, 180.0]},
}

## Small firs in the undergrowth. They bend when somebody walks through, so they have materials of their own.
const SAPLING: Dictionary = {"id": "fir_sapling", "seed": 14, "height": 1.35, "radius": 0.016, "crown": 0.04, "limbs": 52, "tip": 0.5,
	"length": 0.36, "stubs": 0, "droop": -0.05, "quality": 1, "ranges": [14.0, 48.0]}
const BEND_FERN: Shader = preload("res://arena/forest/bend_plant.gdshader")
const BEND_NEEDLES: Shader = preload("res://arena/forest/bend_needles.gdshader")
## Where a thin tree breaks, at size 1.
const BREAK_M: float = 0.45


## Saves the tree's meshes and scene in `dir` and returns the scene's path. Needs a window for the pictures.
static func make(kind: ForestRules.Kind, dir: String) -> String:
	var shape: Dictionary = KINDS[kind]
	var bark: Material = load(dir + ("m_dead_wood.tres" if kind == ForestRules.Kind.DEAD else "m_bark.tres"))
	var needles: Material = load(dir + "m_needles.tres")
	var near: ArrayMesh = _mesh(shape, bark, needles, false)
	var middle: ArrayMesh = _mesh(shape, bark, needles, true)
	var meshes: Array[Mesh] = [near, middle, await _flat_picture(near, needles)]
	return save_levels(shape.id, meshes, dir)


static func make_sapling(dir: String) -> String:
	var bark: ShaderMaterial = load(dir + "m_sapling_bark.tres")
	var needles: ShaderMaterial = load(dir + "m_sapling_needles.tres")
	return save_levels(SAPLING.id, [_mesh(SAPLING, bark, needles, false), _mesh(SAPLING, bark, needles, true)], dir)


## Cuts the near mesh of a thin tree in two: "fir_broken.res" (its foot at the break) and "fir_stump.res".
static func make_broken(kind: ForestRules.Kind, dir: String) -> void:
	var whole: Mesh = load(dir + KINDS[kind].id + "_lod0.res")
	for upper: bool in [true, false]:
		var part: ArrayMesh = ArrayMesh.new()
		for surface: int in whole.get_surface_count():
			# Flat needles pressed against the cut would look odd, so the stump has none.
			if not upper and surface > 0:
				continue
			var arrays: Array = whole.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var kept: PackedInt32Array = PackedInt32Array()
			for i: int in range(0, faces.size(), 3):
				var inside: bool = false
				for k: int in 3:
					inside = inside or (points[faces[i + k]].y > BREAK_M) == upper
				if inside:
					kept.append_array(faces.slice(i, i + 3))
			# The torn end is a little uneven.
			for i: int in points.size():
				if (points[i].y > BREAK_M) != upper:
					points[i].y = BREAK_M + sin(i * 2.4) * 0.035
				if upper:
					points[i].y -= BREAK_M
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_INDEX] = kept
			part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			part.surface_set_material(surface, whole.surface_get_material(surface))
		ResourceSaver.save(part, dir + ("fir_broken.res" if upper else "fir_stump.res"), ResourceSaver.FLAG_COMPRESS)


## What hides people behind the crown: a cone inside the needles, `size` times as large as the mesh. Between the tips
## of the branches guards still see through.
static func crown_shape(mesh: Mesh, size: float) -> ConvexPolygonShape3D:
	var points: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var low: float = INF
	var top: float = 0.0
	var wide: float = 0.0
	for p: Vector3 in points:
		low = minf(low, p.y)
		top = maxf(top, p.y)
		wide = maxf(wide, Vector2(p.x, p.z).length())
	low = maxf(low, 0.0)
	var cone: PackedVector3Array = PackedVector3Array([Vector3.UP * top * 0.96 * size])
	for i: int in 8:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * wide
		cone.append((out * 0.55 + Vector3.UP * lerpf(low, top, 0.05)) * size)
		cone.append((out * 0.62 + Vector3.UP * lerpf(low, top, 0.2)) * size)
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = cone
	return shape


## Saves a thing's meshes, nearest first, and a scene that Terrain3D can plant. Returns the scene's path.
static func save_levels(id: String, meshes: Array[Mesh], dir: String) -> String:
	var scene: Node3D = Node3D.new()
	scene.name = id.to_pascal_case()
	for lod: int in meshes.size():
		var part: MeshInstance3D = MeshInstance3D.new()
		part.name = "%sLOD%d" % [scene.name, lod]
		var path: String = dir + "%s_lod%d.res" % [id, lod]
		ResourceSaver.save(meshes[lod], path, ResourceSaver.FLAG_COMPRESS)
		part.mesh = load(path)
		scene.add_child(part)
		part.owner = scene
		print(part.name, " triangles ", part.mesh.get_faces().size() / 3)
	var packed: PackedScene = PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, dir + id + ".tscn")
	scene.free()
	return dir + id + ".tscn"


## The tool only wants a tree generator that holds the finished mesh. It must stay out of the scene: there it would
## grow a tree of its own, and that one would be in the picture.
static func _flat_picture(near: ArrayMesh, needles: Material) -> Mesh:
	var stand: CosmoTreeGen = CosmoTreeGen.new()
	stand.auto_generate = false
	stand.foliage_material = needles
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = CosmoTreeGen.COMBINED_NODE_NAME
	body.mesh = near
	stand.add_child(body)
	var picture: MeshInstance3D = await IMPOSTOR.bake(stand, IMPOSTOR.Type.STATIC)
	var mesh: Mesh = picture.mesh
	stand.free()
	picture.free()
	return mesh


static func materials(dir: String) -> void:
	var bark: Texture2D = ForestTextures.save(_picture("fir_bark.jpg"), dir + "t_bark_albedo.res")
	var bumps: Texture2D = ForestTextures.save(_picture("fir_bark_normal.jpg"), dir + "t_bark_normal.res")
	for entry: Array in [["m_bark.tres", Color(1.0, 0.97, 0.93)], ["m_dead_wood.tres", Color(1.25, 1.24, 1.24)]]:
		var wood: StandardMaterial3D = StandardMaterial3D.new()
		wood.albedo_color = entry[1]
		wood.albedo_texture = bark
		wood.normal_enabled = true
		wood.normal_texture = bumps
		wood.roughness = 0.95
		ResourceSaver.save(wood, dir + entry[0])
	var needles: ShaderMaterial = ShaderMaterial.new()
	needles.shader = LEAVES
	needles.set_shader_parameter(&"albedo_texture", ForestTextures.save_cutout(_picture("fir_branch.png"), dir + "t_fir_branch.res"))
	needles.set_shader_parameter(&"albedo", Color(0.8, 0.86, 0.8))
	needles.set_shader_parameter(&"alpha_scissor_threshold", 0.5)
	needles.set_shader_parameter(&"backlight", Color(0.1, 0.13, 0.05))
	needles.set_shader_parameter(&"wind_strength", 0.05)
	ResourceSaver.save(needles, dir + "m_needles.tres")
	var small: ShaderMaterial = ShaderMaterial.new()
	small.shader = BEND_NEEDLES
	small.set_shader_parameter(&"albedo_texture", needles.get_shader_parameter(&"albedo_texture"))
	small.set_shader_parameter(&"albedo", needles.get_shader_parameter(&"albedo"))
	small.set_shader_parameter(&"backlight", needles.get_shader_parameter(&"backlight"))
	ResourceSaver.save(small, dir + "m_sapling_needles.tres")
	ResourceSaver.save(bending(bark, Color(1.0, 0.97, 0.93), Color.BLACK), dir + "m_sapling_bark.tres")


## A material for plants that give way.
static func bending(picture: Texture2D, tint: Color, backlight: Color) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = BEND_FERN
	material.set_shader_parameter(&"albedo_texture", picture)
	material.set_shader_parameter(&"albedo", tint)
	material.set_shader_parameter(&"backlight", backlight)
	return material


static func _picture(file: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(SOURCE + file))


static func _mesh(shape: Dictionary, bark: Material, needles: Material, simple: bool) -> ArrayMesh:
	var trunk: CosmoTrunkParams = CosmoTrunkParams.new()
	trunk.height = shape.height
	trunk.radius_bottom = shape.radius
	trunk.radius_top = 0.015
	trunk.lean = shape.height * 0.012
	trunk.wobble = shape.height * 0.006
	trunk.flare = 0.55
	trunk.flare_height = 0.05
	trunk.sink_depth = minf(shape.height * 0.05, 0.8)
	trunk.quality = 1 if simple else shape.quality
	var tree: CosmoTreeGen = CosmoTreeGen.new()
	tree.auto_generate = false
	tree.noise_seed = shape.seed
	tree.trunk_params = trunk
	tree.create_foliage = false
	tree.trunk_material = bark
	tree.texel_density = 1024.0 / BARK_M
	tree.generate()
	var arrays: Array = tree.get_meshes(0)[0].mesh.surface_get_arrays(0)
	tree.free()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Limbs grow from the same trunk line for both meshes, or the tree would change shape with distance.
	trunk.quality = 1
	var stem: RefCounted = TRUNK.generate_trunks(shape.seed, trunk)[0]
	var limbs: Array = LIMBS.grow_branches(stem, _limbs(shape))
	var stubs: Array = LIMBS.grow_branches(stem, _stubs(shape))
	if not simple:
		for limb: RefCounted in limbs + stubs:
			var first: int = points.size()
			MESHES.append_tube(points, faces, limb.points, limb.radii, 3)
			MESHES.append_tube_uvs(uvs, points, first, limb.points.size(), 3, 1.0 / BARK_M, Vector2.ZERO)
	var mesh: ArrayMesh = MESHES.build_mesh(points, faces, false, uvs)
	mesh.surface_set_name(0, "bark")
	mesh.surface_set_material(0, bark)
	if not limbs.is_empty():
		_add_needles(mesh, stem, limbs, shape, simple)
		mesh.surface_set_name(1, "foliage")
		mesh.surface_set_material(1, needles)
	return mesh


## The living limbs: longest a little above the crown's lower edge, short at the top.
static func _limbs(shape: Dictionary) -> CosmoBranchLevel:
	var cone: Curve = Curve.new()
	cone.add_point(Vector2(0.0, 0.7))
	cone.add_point(Vector2(shape.crown, 0.8))
	cone.add_point(Vector2(shape.crown + 0.12, 1.0))
	cone.add_point(Vector2(1.0, shape.get("tip", 0.2)))
	var level: CosmoBranchLevel = CosmoBranchLevel.new()
	level.count = shape.limbs
	level.start = shape.crown
	level.end = 0.985
	level.angle = 78.0
	level.length = shape.length
	level.length_curve = cone
	level.radius = 0.2
	level.segments = 2
	level.gnarl = 0.14
	level.up_force = shape.droop
	return level


## Dead limbs below the crown; a dead tree has nothing else.
static func _stubs(shape: Dictionary) -> CosmoBranchLevel:
	var level: CosmoBranchLevel = CosmoBranchLevel.new()
	level.count = shape.stubs
	level.start = 0.1
	level.end = minf(shape.crown + 0.08, 0.96)
	level.angle = 84.0
	level.length = shape.length * (0.9 if shape.limbs == 0 else 0.5)
	level.radius = 0.16
	level.segments = 2
	level.gnarl = 0.45
	level.up_force = -0.2
	level.broken_chance = 0.5
	return level


## A bent, roof-shaped card along each limb, so the branch is seen from the side as well as from below.
static func _add_needles(mesh: ArrayMesh, stem: RefCounted, limbs: Array, shape: Dictionary, simple: bool) -> void:
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()
	var faces: PackedInt32Array = PackedInt32Array()
	var reach: float = shape.height * shape.length
	var rows: int = 1 if simple else 3
	for i: int in limbs.size():
		# From afar two of three limbs, wider, look the same.
		if simple and i % 3 == 2:
			continue
		var limb: RefCounted = limbs[i]
		var length: float = limb.get_length() * 1.18
		var wide: float = length * (0.44 if simple else 0.36)
		var fall: float = deg_to_rad(24.0 + 16.0 * absf(sin(i * 2.7)))
		var first: int = points.size()
		for row: int in rows + 1:
			var t: float = float(row) / rows
			var at: Vector3 = limb.sample(t) + (limb.tangent_at(1.0) * limb.get_length() * 0.18 if row == rows else Vector3.ZERO)
			var along: Vector3 = limb.tangent_at(minf(t, 0.99))
			var side: Vector3 = along.cross(Vector3.UP).normalized()
			var above: Vector3 = side.cross(along).normalized()
			for s: int in [-1, 0, 1]:
				var p: Vector3 = at + side * s * wide * cos(fall) - above * absf(s) * wide * sin(fall)
				points.append(p)
				var out: Vector3 = Vector3(p.x, 0.0, p.z)
				normals.append((above * 0.75 + side * s * 0.35 + out.normalized() * 0.55).normalized())
				# Dark near the trunk and low in the crown.
				var light: float = lerpf(0.3, 1.0, smoothstep(0.1, 0.95, out.length() / reach))
				light = maxf(light, smoothstep(0.75, 1.0, p.y / shape.height))
				colors.append(Color(light, light, light))
				uvs.append(Vector2(0.5 + s * 0.5, 1.0 - t))
		for row: int in rows:
			for s: int in 2:
				var a: int = first + row * 3 + s
				faces.append_array(PackedInt32Array([a, a + 3, a + 4, a, a + 4, a + 1]))
	# The top shoot: two crossed cards.
	var top: Vector3 = stem.tip()
	for turn: int in 2:
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2.0) * shape.height * 0.03
		var first: int = points.size()
		var low: Vector3 = top + Vector3.DOWN * shape.height * 0.08
		points.append_array(PackedVector3Array([low - side, low + side, top + side + Vector3.UP * 0.2, top - side + Vector3.UP * 0.2]))
		uvs.append_array(PackedVector2Array([Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0)]))
		for k: int in 4:
			normals.append(Vector3.UP)
			colors.append(Color.WHITE)
		faces.append_array(PackedInt32Array([first, first + 3, first + 2, first, first + 2, first + 1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = faces
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
