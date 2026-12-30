extends Node
## Developer tool: makes the forest test area (forest.tscn and the files beside it) from the numbers below.
## Run after changing them, with a window, because the far trees are photographed:
##   godot --path . res://arena/forest/build_forest.tscn
## Edits in forest.tscn are lost when this runs again. Put things by hand in forest_by_hand.tscn: it is shown in the
## forest and never written here.

const DIR: String = "res://arena/forest/"
const BY_HAND: String = DIR + "forest_by_hand.tscn"
const BIOME: BiomeSettings = preload("res://data/world/biomes/blackfir.tres")
const MODIFIERS: String = "res://addons/proton_scatter/src/modifiers/"
const SHAPES: String = "res://addons/proton_scatter/src/shapes/"
## The land covers x -256 to 0 and z -128 to 128. The training course stands on its east edge.
const WIDTH: int = 256
const COURSE_HALF: float = 30.5
const GATE_Z: float = 20.0
## The land trees can stand on: all of it without the course, the guard post and the border.
const WOODED_M2: float = 54000.0
## Trees come in these sizes, so that their solid trunks can share shapes.
const SIZES: Array[float] = [0.84, 1.0, 1.16]
## Terrain3D counts its meshes: the kinds of firs come first.
const GRASS_ID: int = 4
const GRASS: int = 45000
const ROCKS: int = 130

var _hills: FastNoiseLite = FastNoiseLite.new()
var _bumps: FastNoiseLite = FastNoiseLite.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	await get_tree().process_frame  # the far-tree pictures need the window's root to be ready
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "data"))
	_hills.seed = 4
	_hills.frequency = 0.011
	_hills.fractal_octaves = 3
	_bumps.seed = 9
	_bumps.frequency = 0.06
	_rng.seed = 21
	var forest: Node3D = Node3D.new()
	forest.name = "Forest"
	add_child(forest)
	ForestTrees.materials(DIR)
	var firs: Dictionary = {}
	for kind: ForestRules.Kind in ForestTrees.KINDS:
		firs[kind] = await ForestTrees.make(kind, DIR)
	_rock_scene()
	var terrain: Terrain3D = _terrain(forest)
	_plant(forest, terrain, firs)
	_grass(terrain)
	_scatter_rocks(forest)
	_edges(forest)
	forest.add_child((load(BY_HAND) as PackedScene).instantiate())
	terrain.data.save_directory(DIR + "data")
	for child: Node in forest.get_children():
		_own(child, forest)
	var packed: PackedScene = PackedScene.new()
	packed.pack(forest)
	print("Guard post centre: ", Vector3(PostSite.CENTER_X, land_height(PostSite.CENTER_X, path_z(PostSite.CENTER_X)),
		path_z(PostSite.CENTER_X)))
	print("Forest saved: ", error_string(ResourceSaver.save(packed, DIR + "forest.tscn")))
	_link_land()
	get_tree().quit()


## Points the saved scene at the saved land. Terrain3D 1.1.0 crashes when the folder is set on the node that made it.
func _link_land() -> void:
	var text: String = FileAccess.get_file_as_string(DIR + "forest.tscn")
	var node: String = '[node name="Terrain" type="Terrain3D"'
	var line_end: int = text.find("\n", text.find(node)) + 1
	var file: FileAccess = FileAccess.open(DIR + "forest.tscn", FileAccess.WRITE)
	file.store_string(text.insert(line_end, 'data_directory = "%sdata"\n' % DIR))
	file.close()


# --- Land ---------------------------------------------------------------------------------------------

## The path starts at the door in the course's west wall and winds west.
func path_z(x: float) -> float:
	var along: float = -COURSE_HALF - x
	return GATE_Z + sin(along * 0.036) * 22.0 * smoothstep(0.0, 30.0, along) - along * 0.12


func land_height(x: float, z: float) -> float:
	var post_z: float = path_z(PostSite.CENTER_X)
	var weight: float = PostSite.level_weight(x, z, post_z)
	if weight <= 0.0:
		return _wild_height(x, z)
	return lerpf(_wild_height(x, z), _wild_height(PostSite.CENTER_X, post_z), weight)


## True on the guard post's level ground and `margin` metres around it.
func _at_post(at: Vector2, margin: float) -> bool:
	return maxf(absf(at.x - PostSite.CENTER_X), absf(at.y - path_z(PostSite.CENTER_X))) < PostSite.HALF + margin


func _wild_height(x: float, z: float) -> float:
	var outside: float = maxf(-x - COURSE_HALF, absf(z) - COURSE_HALF)
	if outside < 0.0:
		return -0.05 if outside > -1.0 else -0.5  # hidden under the course's floor
	var grow: float = smoothstep(2.0, 30.0, outside)
	var ridge: float = smoothstep(75.0, 126.0, absf(z)) * 17.0 + smoothstep(195.0, 254.0, -x) * 20.0
	var free: float = _hills.get_noise_2d(x, z) * 17.0 + _bumps.get_noise_2d(x, z) * 0.9 + ridge
	var trail: float = _hills.get_noise_2d(x, path_z(x)) * 17.0 + smoothstep(195.0, 254.0, -x) * 20.0
	var on_path: float = 1.0 - smoothstep(1.5, 12.0, absf(z - path_z(x)))
	return -0.03 + lerpf(free, trail, on_path) * grow


func _terrain(forest: Node3D) -> Terrain3D:
	var terrain: Terrain3D = Terrain3D.new()
	terrain.name = "Terrain"
	terrain.free_editor_textures = false
	forest.add_child(terrain)
	# The default settings cost twice as much on the laptop (docs/design/world-tools-and-assets.md, section 6).
	terrain.mesh_size = 16
	terrain.mesh_lods = 5
	terrain.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
	terrain.region_size = Terrain3D.SIZE_128
	# Solid everywhere, not only near the player: rocks are dropped onto it, and guards walk on it.
	terrain.collision_mode = Terrain3DCollision.FULL_GAME
	terrain.set_meta(&"surface", &"grass")
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.auto_shader_enabled = true
	terrain.material.set_shader_param(&"auto_slope", 1.3)
	terrain.material.shader_override = load("res://addons/terrain_3d/extras/shaders/lightweight.gdshader")
	terrain.material.shader_override_enabled = true
	var grounds: Array = [
		["rock", Color(0.17, 0.17, 0.165), Color(0.42, 0.41, 0.385), 0.012, 5.0, 0.85, Color(0, 0, 0, 0), 0.12],
		["needles", Color(0.075, 0.065, 0.035), Color(0.23, 0.2, 0.1), 0.03, 4.0, 0.95, Color(0.24, 0.18, 0.1, 0.55), 0.3],
		["dirt", Color(0.13, 0.1, 0.07), Color(0.34, 0.28, 0.2), 0.02, 3.0, 0.92, Color(0, 0, 0, 0), 0.2],
	]
	for i: int in grounds.size():
		var g: Array = grounds[i]
		var images: Array[Image] = ForestTextures.surface(g[1], g[2], g[3], g[4], g[5], 30 + i, 1024, 1.0, g[6])
		var texture: Terrain3DTextureAsset = Terrain3DTextureAsset.new()
		texture.name = g[0]
		texture.albedo_texture = ForestTextures.save(images[0], DIR + "t_%s_albedo.res" % g[0])
		texture.normal_texture = ForestTextures.save(images[1], DIR + "t_%s_normal.res" % g[0])
		texture.uv_scale = g[7]
		terrain.assets.set_texture_asset(i, texture)
	var heights: Image = Image.create_empty(WIDTH, WIDTH, false, Image.FORMAT_RF)
	for x: int in WIDTH:
		for y: int in WIDTH:
			heights.set_pixel(x, y, Color(land_height(x - WIDTH, y - WIDTH / 2), 0.0, 0.0))
	terrain.data.import_images([heights, null, null], Vector3(-WIDTH, 0.0, -WIDTH / 2), 0.0, 1.0)
	for x: int in range(-WIDTH, -30):
		for z: int in range(-WIDTH / 2, WIDTH / 2):
			var off: float = absf(z - path_z(x)) + _bumps.get_noise_2d(x * 4.0, z * 4.0) * 0.8
			if off < 3.0:
				var at: Vector3 = Vector3(x, 0.0, z)
				terrain.data.set_control_auto(at, false)
				terrain.data.set_control_base_id(at, 1)
				terrain.data.set_control_overlay_id(at, 2)
				terrain.data.set_control_blend(at, 1.0 - smoothstep(1.0, 3.0, off))
	terrain.data.update_maps(Terrain3DRegion.TYPE_MAX, true, true)
	ResourceSaver.save(terrain.material, DIR + "terrain_material.tres")
	terrain.material.take_over_path(DIR + "terrain_material.tres")
	return terrain


# --- Trees and grass ----------------------------------------------------------------------------------

func _plant(forest: Node3D, terrain: Terrain3D, firs: Dictionary) -> void:
	for kind: ForestRules.Kind in firs:
		var fir: Terrain3DMeshAsset = Terrain3DMeshAsset.new()
		fir.name = (firs[kind] as String).get_file().get_basename()
		terrain.assets.set_mesh_asset(kind, fir)
		fir.scene_file = load(firs[kind])
		var ranges: Array = ForestTrees.KINDS[kind].ranges
		fir.last_lod = ranges.size() - 1
		# The flat pictures cast no shadow.
		fir.last_shadow_lod = 1
		for lod: int in ranges.size():
			fir.set("lod%d_range" % lod, ranges[lod])
	var trunks: StaticBody3D = StaticBody3D.new()
	trunks.name = "Trunks"
	trunks.set_meta(&"surface", &"wood")
	forest.add_child(trunks)
	var placed: Dictionary = {}
	var wanted: Dictionary = ForestRules.kinds(ForestRules.tree_count(BIOME.tree_density, WOODED_M2), BIOME.tree_size, BIOME.dead_share)
	# The largest first: they need the most room.
	for kind: ForestRules.Kind in firs:
		var shapes: Array[CylinderShape3D] = []
		for size: float in SIZES:
			var shape: CylinderShape3D = CylinderShape3D.new()
			shape.radius = ForestTrees.KINDS[kind].radius * size
			shape.height = 8.0
			shapes.append(shape)
		var transforms: Array[Transform3D] = []
		var tries: int = 0
		while transforms.size() < wanted[kind] and tries < 60000:
			tries += 1
			var at: Vector2 = Vector2(_rng.randf_range(-250.0, -4.0), _rng.randf_range(-122.0, 122.0))
			if not _free_for(at, kind) or not ForestRules.has_room(at, kind, placed):
				continue
			ForestRules.place(at, kind, placed)
			var size: int = _rng.randi() % SIZES.size()
			var ground: Vector3 = Vector3(at.x, land_height(at.x, at.y), at.y)
			transforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * SIZES[size]), ground))
			# Young firs give way.
			if kind != ForestRules.Kind.YOUNG:
				var shape: CollisionShape3D = CollisionShape3D.new()
				shape.shape = shapes[size]
				shape.position = ground + Vector3.UP * 3.5
				trunks.add_child(shape)
		terrain.instancer.add_transforms(kind, transforms)
		print(ForestTrees.KINDS[kind].id, " ", transforms.size(), " of ", wanted[kind])


func _free_for(at: Vector2, kind: ForestRules.Kind) -> bool:
	var room: float = ForestRules.ROOM_M[kind]
	if maxf(-at.x - COURSE_HALF, absf(at.y) - COURSE_HALF) < 3.5 + room or _steep(at) > 0.75 or _at_post(at, room - 1.0) \
			or absf(at.y - path_z(at.x)) < ForestRules.PATH_M[kind]:
		return false
	# Groups and clearings rather than an even spread; young firs fill the clearings' edges.
	var here: float = _bumps.get_noise_2d(at.x * 0.3 + 500.0, at.y * 0.3)
	return here > _rng.randf_range(-0.6, 0.1 if kind != ForestRules.Kind.YOUNG else -0.05)


func _grass(terrain: Terrain3D) -> void:
	var blades: StandardMaterial3D = StandardMaterial3D.new()
	blades.albedo_texture = ForestTextures.save(ForestTextures.grass(), DIR + "t_grass.res")
	blades.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	blades.alpha_scissor_threshold = 0.4
	blades.cull_mode = BaseMaterial3D.CULL_DISABLED
	blades.roughness = 1.0
	blades.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ResourceSaver.save(blades, DIR + "m_grass.tres")
	var grass: Terrain3DMeshAsset = Terrain3DMeshAsset.new()
	grass.name = "grass"
	terrain.assets.set_mesh_asset(GRASS_ID, grass)
	grass.generated_type = Terrain3DMeshAsset.TYPE_TEXTURE_CARD
	grass.generated_size = Vector2(0.9, 0.6)
	grass.height_offset = 0.28
	grass.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
	grass.material_override = load(DIR + "m_grass.tres")
	grass.lod0_range = 32.0
	var tufts: Array[Transform3D] = []
	while tufts.size() < GRASS:
		var at: Vector2 = Vector2(_rng.randf_range(-250.0, -2.0), _rng.randf_range(-124.0, 124.0))
		if maxf(-at.x - COURSE_HALF, absf(at.y) - COURSE_HALF) < 0.7 or absf(at.y - path_z(at.x)) < 1.8 or _steep(at) > 0.8 \
				or _at_post(at, -3.0):
			continue
		if _bumps.get_noise_2d(at.x * 1.5, at.y * 1.5) < _rng.randf_range(-0.6, 0.3):
			continue
		tufts.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.25)),
			Vector3(at.x, land_height(at.x, at.y), at.y)))
	terrain.instancer.add_transforms(GRASS_ID, tufts)
	ResourceSaver.save(terrain.assets, DIR + "terrain_assets.tres")
	terrain.assets.take_over_path(DIR + "terrain_assets.tres")
	print("Grass ", tufts.size())


func _steep(at: Vector2) -> float:
	var h: float = land_height(at.x, at.y)
	return maxf(absf(land_height(at.x + 1.0, at.y) - h), absf(land_height(at.x, at.y + 1.0) - h))


# --- Rocks and borders --------------------------------------------------------------------------------

func _rock_scene() -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 18
	ball.rings = 10
	var arrays: Array = ball.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.55
	for i: int in points.size():
		var p: Vector3 = points[i]
		points[i] = p * Vector3(1.0, 0.62, 0.8) * (1.0 + noise.get_noise_3dv(p * 2.0) * 0.75)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		tool.set_smooth_group(-1)
		tool.add_vertex(points[index])
	tool.generate_normals()
	var stone: StandardMaterial3D = StandardMaterial3D.new()
	stone.albedo_color = Color(0.36, 0.355, 0.335)
	stone.roughness = 0.9
	var images: Array[Image] = ForestTextures.surface(Color(0.45, 0.45, 0.44), Color(1.0, 0.99, 0.95), 0.02, 5.0, 0.9, 61, 512)
	images[0].convert(Image.FORMAT_RGB8)
	stone.albedo_texture = ForestTextures.save(images[0], DIR + "t_stone_albedo.res")
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3.ONE * 0.5
	ResourceSaver.save(stone, DIR + "m_stone.tres")
	tool.set_material(load(DIR + "m_stone.tres"))
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Rock"
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = tool.commit()
	body.add_child(mesh)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = mesh.mesh.create_convex_shape()
	body.add_child(shape)
	_own(mesh, body)
	_own(shape, body)
	var packed: PackedScene = PackedScene.new()
	packed.pack(body)
	ResourceSaver.save(packed, DIR + "rock.tscn")
	body.free()


## Rocks are left to ProtonScatter: it places them when the forest loads, and can be changed in the editor.
func _scatter_rocks(forest: Node3D) -> void:
	var scatter: ProtonScatter = ProtonScatter.new()
	scatter.name = "Rocks"
	scatter.global_seed = 12
	scatter.keep_static_colliders = true
	scatter.position = Vector3(-146.0, 0.0, 0.0)
	var stack: ProtonScatterModifierStack = ProtonScatterModifierStack.new()
	var create: Resource = load(MODIFIERS + "create_inside_random.gd").new()
	create.amount = ROCKS
	stack.add(create)
	var vary: Resource = load(MODIFIERS + "randomize_transforms.gd").new()
	vary.rotation = Vector3(15.0, 360.0, 15.0)
	vary.scale = Vector3.ONE * 0.9
	vary.position = Vector3.ZERO
	stack.add(vary)
	var drop: Resource = load(MODIFIERS + "project_on_geometry.gd").new()
	drop.ray_length = 200.0
	drop.ray_offset = 100.0
	stack.add(drop)
	stack.just_created = false
	scatter.modifier_stack = stack
	var item: ProtonScatterItem = ProtonScatterItem.new()
	item.name = "Rock"
	item.source = 1
	item.path = DIR + "rock.tscn"
	item.lod_generate = false
	item.visibility_range_end = 130.0
	scatter.add_child(item)
	var area: ProtonScatterShape = ProtonScatterShape.new()
	area.name = "Area"
	area.shape = load(SHAPES + "box_shape.gd").new()
	area.shape.size = Vector3(200.0, 4.0, 236.0)
	scatter.add_child(area)
	for i: int in 26:
		var x: float = -42.0 - i * 8.0
		var free: ProtonScatterShape = ProtonScatterShape.new()
		free.name = "Path%d" % i
		free.negative = true
		free.shape = load(SHAPES + "sphere_shape.gd").new()
		free.shape.radius = 5.5
		free.position = Vector3(x + 146.0, 0.0, path_z(x))
		scatter.add_child(free)
	var post: ProtonScatterShape = ProtonScatterShape.new()
	post.name = "GuardPost"
	post.negative = true
	post.shape = load(SHAPES + "box_shape.gd").new()
	post.shape.size = Vector3(PostSite.HALF * 2.0, 60.0, PostSite.HALF * 2.0)
	post.position = Vector3(PostSite.CENTER_X + 146.0, 0.0, path_z(PostSite.CENTER_X))
	scatter.add_child(post)
	forest.add_child(scatter)


## Invisible walls so nobody walks off the land.
func _edges(forest: Node3D) -> void:
	var edges: StaticBody3D = StaticBody3D.new()
	edges.name = "Edges"
	forest.add_child(edges)
	for box: Array in [
		[Vector3(-252.0, 30.0, 0.0), Vector3(1.0, 120.0, 256.0)],
		[Vector3(-128.0, 30.0, 124.0), Vector3(256.0, 120.0, 1.0)],
		[Vector3(-128.0, 30.0, -124.0), Vector3(256.0, 120.0, 1.0)],
		[Vector3(-3.0, 30.0, 79.0), Vector3(1.0, 120.0, 97.0)],
		[Vector3(-3.0, 30.0, -79.0), Vector3(1.0, 120.0, 97.0)],
	]:
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = box[1]
		shape.position = box[0]
		edges.add_child(shape)


func _own(node: Node, root: Node) -> void:
	node.owner = root
	if node is Terrain3D or node is ProtonScatterItem or not node.scene_file_path.is_empty():
		return
	for child: Node in node.get_children():
		_own(child, root)
