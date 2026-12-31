extends Node
## Developer tool: makes the forest test area (forest.tscn and the files beside it) from the numbers below.
## Run after changing them, with a window, because the far trees are photographed:
##   godot --path . res://arena/forest/build_forest.tscn
## Edits in forest.tscn are lost when this runs again. Put things by hand in forest_by_hand.tscn: it is shown in the
## forest and never written here.

const DIR: String = "res://arena/forest/"
const BY_HAND: String = DIR + "forest_by_hand.tscn"
const BIOME: BiomeSettings = preload("res://data/world/biomes/blackfir.tres")
## The land covers x -256 to 0 and z -128 to 128. The training course stands on its east edge.
const WIDTH: int = 256
const COURSE_HALF: float = 30.5
const GATE_Z: float = 20.0
## The land trees can stand on: all of it without the course, the guard post and the border.
const WOODED_M2: float = 54000.0
## Trees come in these sizes, so that their solid trunks can share shapes.
const SIZES: Array[float] = [0.84, 1.0, 1.16]
## Terrain3D counts its meshes without gaps: the kinds of firs come first, then fallen firs, the props and grass.
const FALLEN_ID: int = 4
const PROPS_FROM: int = 5
const FALLEN_AT_5: float = 9.0
const GRASS: int = 45000
const SAPLINGS_AT_5: float = 130.0
const SAPLING_SIZES: Array[float] = [0.7, 1.0, 1.35]
## Ferns are pushed aside from this part of their width on.
const FERN_TOUCH: float = 0.38

var _hills: FastNoiseLite = FastNoiseLite.new()
var _bumps: FastNoiseLite = FastNoiseLite.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Where something stands already, see ForestRules.has_room().
var _placed: Dictionary = {}
## Surface -> the body with all solid things of it.
var _solid: Dictionary = {}
## What Terrain3D plants: number of the mesh -> [scene, ranges, transforms].
var _planted: Dictionary = {}
var _thin: ThinTrees
## Plants that rustle, see Undergrowth.
var _plants: PackedVector4Array = PackedVector4Array()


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
	ForestTrees.make_broken(ForestRules.Kind.YOUNG, DIR)
	var terrain: Terrain3D = _terrain(forest)
	ForestProps.materials(DIR)
	for entry: Array in [["Trunks", &"wood"], ["DeadWood", &"wood"], ["Stones", &"concrete"]]:
		var body: StaticBody3D = StaticBody3D.new()
		body.name = entry[0]
		body.set_meta(&"surface", entry[1])
		forest.add_child(body)
		_solid[entry[0]] = body
	for id: String in ["Crowns", "ThinCrowns"]:
		var leaves: StaticBody3D = StaticBody3D.new()
		leaves.name = id
		leaves.collision_layer = PerceptionRules.FOLIAGE_LAYER
		leaves.collision_mask = 0
		forest.add_child(leaves)
		_solid[id] = leaves
	_thin_trees(forest, terrain)
	# The largest first: they need the most room. Standing trees leave the gaps that fallen ones made.
	for i: int in ForestProps.KINDS.size():
		if (ForestProps.KINDS[i].id as String).begins_with("boulder"):
			_scatter(i)
	_fallen()
	_plant(firs)
	for i: int in ForestProps.KINDS.size():
		if not (ForestProps.KINDS[i].id as String).begins_with("boulder"):
			_scatter(i)
	_saplings()
	for id: int in _planted.size():
		_mesh_asset(terrain, id, _planted[id][0], _planted[id][1])
		var transforms: Array[Transform3D] = _planted[id][2]
		terrain.instancer.add_transforms(id, transforms)
	_grass(terrain)
	_undergrowth(forest)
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
	# Name, tint and repeats per metre.
	var grounds: Array = [
		["rock", Color(0.62, 0.62, 0.6), 0.16],
		["floor", Color(0.4, 0.5, 0.52), 0.3],
		["path", Color(0.56, 0.58, 0.58), 0.3],
	]
	for i: int in grounds.size():
		var g: Array = grounds[i]
		var images: Array[Image] = ForestTextures.ground(ForestTrees.SOURCE + "ground_" + g[0])
		var texture: Terrain3DTextureAsset = Terrain3DTextureAsset.new()
		texture.albedo_color = g[1]
		texture.name = g[0]
		texture.albedo_texture = ForestTextures.save(images[0], DIR + "t_%s_albedo.res" % g[0])
		texture.normal_texture = ForestTextures.save(images[1], DIR + "t_%s_normal.res" % g[0])
		texture.uv_scale = g[2]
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

func _plant(firs: Dictionary) -> void:
	var wanted: Dictionary = ForestRules.kinds(ForestRules.tree_count(BIOME.tree_density, WOODED_M2), BIOME.tree_size, BIOME.dead_share)
	for kind: ForestRules.Kind in firs:
		var shapes: Array[CylinderShape3D] = []
		var crowns: Array[Shape3D] = []
		var thin: bool = kind == ForestRules.Kind.YOUNG
		for size: float in SIZES:
			var shape: CylinderShape3D = CylinderShape3D.new()
			shape.radius = ForestTrees.KINDS[kind].radius * size
			shape.height = ForestTrees.KINDS[kind].height * size * 0.8 if thin else 8.0
			shapes.append(shape)
			if ForestTrees.KINDS[kind].limbs > 0:
				crowns.append(ForestTrees.crown_shape(load(DIR + ForestTrees.KINDS[kind].id + "_lod0.res"), size))
		var transforms: Array[Transform3D] = []
		var tries: int = 0
		while transforms.size() < wanted[kind] and tries < 60000:
			tries += 1
			var at: Vector2 = Vector2(_rng.randf_range(-250.0, -4.0), _rng.randf_range(-122.0, 122.0))
			if not _free_for(at, kind) or not ForestRules.has_room(at, ForestRules.ROOM_M[kind], _placed):
				continue
			ForestRules.place(at, ForestRules.ROOM_M[kind], _placed)
			var size: int = _rng.randi() % SIZES.size()
			var ground: Vector3 = Vector3(at.x, land_height(at.x, at.y), at.y)
			transforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * SIZES[size]), ground))
			var standing: Transform3D = Transform3D(transforms[-1].basis.orthonormalized(), ground)
			_add_solid("ThinTrees" if thin else "Trunks", shapes[size],
				standing.translated(Vector3.UP * (shapes[size].height * 0.5 if thin else 3.5)))
			if not crowns.is_empty():
				_add_solid("ThinCrowns" if thin else "Crowns", crowns[size], standing)
		_planted[int(kind)] = [firs[kind], ForestTrees.KINDS[kind].ranges, transforms]
		print(ForestTrees.KINDS[kind].id, " ", transforms.size(), " of ", wanted[kind])


## The trunks of young firs break when they are shot.
func _thin_trees(forest: Node3D, terrain: Terrain3D) -> void:
	var fir: Dictionary = ForestTrees.KINDS[ForestRules.Kind.YOUNG]
	_thin = ThinTrees.new()
	_thin.name = "ThinTrees"
	_thin.set_meta(&"surface", &"wood")
	forest.add_child(_thin)
	_thin.terrain = terrain
	_thin.crowns = _solid["ThinCrowns"]
	_thin.mesh_id = ForestRules.Kind.YOUNG
	_thin.trunk_radius = fir.radius
	_thin.tree_height = fir.height
	_thin.break_height = ForestTrees.BREAK_M
	_thin.broken = load(DIR + "fir_broken.res")
	_thin.stump = load(DIR + "fir_stump.res")
	_solid["ThinTrees"] = _thin


## Small firs between the trees and at the clearings' edges. With dice of their own, so that everything else stays
## where it was before there were any.
func _saplings() -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 33
	var scene: String = ForestTrees.make_sapling(DIR)
	var crowns: Array[Shape3D] = []
	for size: float in SAPLING_SIZES:
		crowns.append(ForestTrees.crown_shape(load(DIR + ForestTrees.SAPLING.id + "_lod0.res"), size))
	var reach: float = ForestTrees.SAPLING.height * ForestTrees.SAPLING.length
	var wanted: int = ForestRules.count(SAPLINGS_AT_5, BIOME.undergrowth, WOODED_M2)
	var transforms: Array[Transform3D] = []
	var tries: int = 0
	while transforms.size() < wanted and tries < 60000:
		tries += 1
		var at: Vector2 = Vector2(dice.randf_range(-249.0, -4.0), dice.randf_range(-121.0, 121.0))
		if not _open(at, 0.5, 2.3) or _steep(at) > 0.5 or not ForestRules.has_room(at, 0.4, _placed) \
				or absf(_wooded(at) + 0.05) > dice.randf_range(0.05, 0.4):
			continue
		ForestRules.place(at, 0.4, _placed)
		var size: int = dice.randi() % SAPLING_SIZES.size()
		var standing: Transform3D = Transform3D(Basis(Vector3.UP, dice.randf() * TAU), Vector3(at.x, land_height(at.x, at.y), at.y))
		transforms.append(standing.scaled_local(Vector3.ONE * SAPLING_SIZES[size]))
		_add_solid("Crowns", crowns[size], standing)
		_plants.append(Vector4(standing.origin.x, standing.origin.y, standing.origin.z, reach * SAPLING_SIZES[size] * 0.75))
	_planted[_planted.size()] = [scene, ForestTrees.SAPLING.ranges, transforms]
	print("saplings ", transforms.size(), " of ", wanted)


func _undergrowth(forest: Node3D) -> void:
	var node: Undergrowth = Undergrowth.new()
	node.name = "Undergrowth"
	node.plants = _plants
	for file: String in ["m_fern", "m_grass", "m_sapling_needles", "m_sapling_bark"]:
		node.materials.append(load(DIR + file + ".tres"))
	node.needles = load(DIR + "m_needles.tres")
	forest.add_child(node)


func _free_for(at: Vector2, kind: ForestRules.Kind) -> bool:
	if not _open(at, ForestRules.ROOM_M[kind], ForestRules.PATH_M[kind]) or _steep(at) > 0.75:
		return false
	# Groups and clearings rather than an even spread; young firs fill the clearings' edges.
	return _wooded(at) > _rng.randf_range(-0.6, 0.1 if kind != ForestRules.Kind.YOUNG else -0.05)


## Clear of the course, the guard post and the path.
func _open(at: Vector2, room: float, from_path: float) -> bool:
	return maxf(-at.x - COURSE_HALF, absf(at.y) - COURSE_HALF) > 3.5 + room and not _at_post(at, room - 1.0) \
		and absf(at.y - path_z(at.x)) > from_path


## High in the groups of trees, low in the clearings (about -0.6 to 0.6).
func _wooded(at: Vector2) -> float:
	return _bumps.get_noise_2d(at.x * 0.3 + 500.0, at.y * 0.3)


## Dead firs that have fallen, with the meshes of the standing ones. No flat picture: that one always stands.
func _fallen() -> void:
	var fir: Dictionary = ForestTrees.KINDS[ForestRules.Kind.DEAD]
	var meshes: Array[Mesh] = [load(DIR + "fir_dead_lod0.res"), load(DIR + "fir_dead_lod1.res")]
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = fir.radius * 0.8
	shape.height = fir.height * 0.8
	var transforms: Array[Transform3D] = []
	var wanted: int = ForestRules.count(FALLEN_AT_5, BIOME.dead_wood, WOODED_M2)
	var tries: int = 0
	while transforms.size() < wanted and tries < 20000:
		tries += 1
		var foot: Vector2 = _somewhere()
		var way: Vector2 = Vector2.RIGHT.rotated(_rng.randf() * TAU)
		var free: bool = true
		for k: int in 7:
			var at: Vector2 = foot + way * fir.height * k / 6.0
			free = free and _inside(at) and _open(at, 1.0, 3.0) and ForestRules.has_room(at, 0.4, _placed)
		var lying: Variant = _lay(foot, way, fir.height, fir.radius * 0.6)
		if not free or lying == null:
			continue
		for k: int in 7:
			ForestRules.place(foot + way * fir.height * k / 6.0, 0.4, _placed)
		# The tree's own axis is up; lying down, it points along the ground.
		var place: Transform3D = lying
		var along: Vector3 = place.basis.x
		var basis: Basis = Basis(Quaternion(Vector3.UP, along)) * Basis(Vector3.UP, _rng.randf() * TAU)
		transforms.append(Transform3D(basis, place.origin - along * fir.height * 0.5))
		_add_solid("DeadWood", shape, Transform3D(basis, place.origin - along * fir.height * 0.1))
	_planted[FALLEN_ID] = [ForestTrees.save_levels("fir_fallen", meshes, DIR), [26.0, 110.0], transforms]
	print("fallen ", transforms.size(), " of ", wanted)


## Middle and direction (its X axis) of something long lying at `foot`; null when the ground is too uneven.
func _lay(foot: Vector2, way: Vector2, length: float, lift: float) -> Variant:
	var end: Vector2 = foot + way * length
	var a: Vector3 = Vector3(foot.x, land_height(foot.x, foot.y), foot.y)
	var b: Vector3 = Vector3(end.x, land_height(end.x, end.y), end.y)
	for k: int in range(1, 6):
		var on: Vector3 = a.lerp(b, k / 6.0)
		if absf(land_height(on.x, on.z) - on.y) > 0.3:
			return null
	var along: Vector3 = (b - a).normalized()
	var side: Vector3 = along.cross(Vector3.UP).normalized()
	return Transform3D(Basis(along, side.cross(along), side), (a + b) * 0.5 + Vector3.UP * lift)


func _scatter(index: int) -> void:
	var kind: Dictionary = ForestProps.KINDS[index]
	var made: Dictionary = ForestProps.make(kind, DIR)
	var wanted: int = ForestRules.count(kind.at_5, BIOME.get(kind.strength), WOODED_M2)
	var fern: bool = kind.strength == "undergrowth"
	var transforms: Array[Transform3D] = []
	var tries: int = 0
	while transforms.size() < wanted and tries < 60000:
		tries += 1
		var at: Vector2 = _somewhere()
		if not _open(at, kind.room, kind.path) or (kind.room > 0.0 and not ForestRules.has_room(at, kind.room, _placed)):
			continue
		# Ferns grow in patches, under the trees rather than in the clearings.
		if fern and (_steep(at) > 0.8 or _bumps.get_noise_2d(at.x * 1.2 - 300.0, at.y * 1.2) + _wooded(at) * 0.4 < _rng.randf_range(-0.1, 0.35)):
			continue
		var size: int = _rng.randi() % (kind.sizes as Array).size()
		var scale: float = kind.sizes[size]
		var turn: float = _rng.randf() * TAU
		var down: Vector3 = Vector3.DOWN * made.height * scale * kind.sink
		var place: Transform3D
		if kind.has("length"):
			var way: Vector2 = Vector2.RIGHT.rotated(turn)
			var lying: Variant = _lay(at - way * kind.length * scale * 0.5, way, kind.length * scale, 0.0)
			if lying == null:
				continue
			place = lying
		else:
			if kind.id == "stump_a" and _steep(at) > 0.4:
				continue
			var up: Vector3 = Vector3.UP.slerp(_slope(at), 0.7 if kind.solid != "none" else 1.0)
			place = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn), Vector3(at.x, land_height(at.x, at.y), at.y))
			# On uneven ground it rests on the lowest spot under it, so that no edge hangs in the air.
			if kind.solid != "none":
				for k: int in 8:
					var rim: Vector2 = Vector2.RIGHT.rotated(k * PI / 4.0) * made.width * scale * 0.4
					var spot: Vector3 = place.origin + place.basis * Vector3(rim.x, 0.0, rim.y)
					down.y = minf(down.y, land_height(spot.x, spot.z) - spot.y + down.y * 0.5)
		place.origin += down
		if kind.room > 0.0:
			ForestRules.place(at, kind.room, _placed)
		if kind.solid != "none":
			_add_solid("DeadWood" if kind.surface == &"wood" else "Stones", made.shapes[size], place)
		transforms.append(place.scaled_local(Vector3.ONE * scale))
		if fern:
			_plants.append(Vector4(place.origin.x, place.origin.y, place.origin.z, made.width * scale * FERN_TOUCH))
	_planted[PROPS_FROM + index] = [made.scene, kind.ranges, transforms]
	print(kind.id, " ", transforms.size(), " of ", wanted)


func _mesh_asset(terrain: Terrain3D, id: int, scene: String, ranges: Array) -> void:
	var asset: Terrain3DMeshAsset = Terrain3DMeshAsset.new()
	asset.name = scene.get_file().get_basename()
	terrain.assets.set_mesh_asset(id, asset)
	asset.scene_file = load(scene)
	asset.last_lod = ranges.size() - 1
	# Neither the farthest version of anything nor small plants cast a shadow.
	asset.last_shadow_lod = mini(ranges.size() - 1, 1)
	if ranges.size() == 1:
		asset.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
	for lod: int in ranges.size():
		asset.set("lod%d_range" % lod, ranges[lod])


func _add_solid(body: String, shape: Shape3D, place: Transform3D) -> void:
	var node: CollisionShape3D = CollisionShape3D.new()
	node.shape = shape
	node.transform = place
	(_solid[body] as Node).add_child(node)


func _somewhere() -> Vector2:
	return Vector2(_rng.randf_range(-249.0, -4.0), _rng.randf_range(-121.0, 121.0))


func _inside(at: Vector2) -> bool:
	return at.x > -249.0 and at.x < -4.0 and absf(at.y) < 121.0


func _slope(at: Vector2) -> Vector3:
	return Vector3(land_height(at.x - 0.5, at.y) - land_height(at.x + 0.5, at.y), 1.0,
		land_height(at.x, at.y - 0.5) - land_height(at.x, at.y + 0.5)).normalized()


func _grass(terrain: Terrain3D) -> void:
	var blades: ShaderMaterial = ForestTrees.bending(ForestTextures.save(ForestTextures.grass(), DIR + "t_grass.res"),
		Color.WHITE, Color.BLACK)
	blades.set_shader_parameter(&"alpha_scissor_threshold", 0.4)
	blades.set_shader_parameter(&"wind_strength", 0.02)
	ResourceSaver.save(blades, DIR + "m_grass.tres")
	var grass: Terrain3DMeshAsset = Terrain3DMeshAsset.new()
	grass.name = "grass"
	terrain.assets.set_mesh_asset(_planted.size(), grass)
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
		# Grass wants light: much of it in the clearings, little under the trees.
		if _bumps.get_noise_2d(at.x * 1.5, at.y * 1.5) - _wooded(at) * 1.4 < _rng.randf_range(-0.4, 0.4):
			continue
		tufts.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.25)),
			Vector3(at.x, land_height(at.x, at.y), at.y)))
	terrain.instancer.add_transforms(_planted.size(), tufts)
	ResourceSaver.save(terrain.assets, DIR + "terrain_assets.tres")
	terrain.assets.take_over_path(DIR + "terrain_assets.tres")
	print("Grass ", tufts.size())


func _steep(at: Vector2) -> float:
	var h: float = land_height(at.x, at.y)
	return maxf(absf(land_height(at.x + 1.0, at.y) - h), absf(land_height(at.x, at.y + 1.0) - h))


# --- Borders -----------------------------------------------------------------------------------------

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
	if node is Terrain3D or not node.scene_file_path.is_empty():
		return
	for child: Node in node.get_children():
		_own(child, root)
