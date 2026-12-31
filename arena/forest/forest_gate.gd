class_name ForestGate
extends Node3D
## The door from the training course to the forest test area (arena/forest/forest.tscn). The forest is read from disk in
## the background once the level runs, put into the level the first time the door opens, and hidden while the door is shut and the player is inside, so the course runs as fast as before.

const FOREST_PATH: String = "res://arena/forest/forest.tscn"
const GROUP: StringName = &"forest_gates"
const POST_PATH: String = "res://arena/guard_post/guard_post.tscn"

var forest: Node3D

var _quality: int = -1
## The distances the forest was made with: Terrain3DMeshAsset -> [near mesh, middle mesh].
var _ranges: Dictionary = {}
## Broken trees of a checkpoint, until the forest is there.
var _saved_trees: Array = []
## Path -> scene, null until it has been read.
var _scenes: Dictionary = {FOREST_PATH: null, POST_PATH: null}

@onready var _door: Door = $Door


func _ready() -> void:
	add_to_group(GROUP)
	for path: String in _scenes:
		ResourceLoader.load_threaded_request(path)


func _physics_process(_delta: float) -> void:
	for path: String in _scenes:
		if _scenes[path] == null and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			_scenes[path] = ResourceLoader.load_threaded_get(path)
	# A checkpoint can also put the player straight outside.
	# A shut door can stop a hair above 0.
	var needed: bool = _door.is_open or _door.open_amount > 0.001 or _player_outside()
	if needed and forest == null:
		forest = _scene(FOREST_PATH).instantiate()
		# The land is laid out around the course's centre, not around this door.
		forest.top_level = true
		forest.add_child(_scene(POST_PATH).instantiate())
		add_child(forest)
		_mend_ground()
		_trees().load_state(_saved_trees)
		_quality = -1
	if forest != null and _quality != Settings.quality:
		_quality = Settings.quality
		_set_tree_detail(SettingsRules.preset(_quality)["tree_detail"])
	if forest != null and forest.visible != needed:
		forest.visible = needed
		# Nobody walks, listens or shoots in a forest that is not there.
		forest.get_node("GuardPost/People").process_mode = PROCESS_MODE_INHERIT if needed else PROCESS_MODE_DISABLED


## Terrain3D leaves the outermost row of its solid ground without heights. The land ends under the training course, and
## whoever walks over that row makes the engine calculate with "not a number" and log a warning in every tick.
func _mend_ground() -> void:
	var body: RID = (forest.get_node("Terrain") as Terrain3D).collision.get_rid()
	for i: int in PhysicsServer3D.body_get_shape_count(body):
		var shape: RID = PhysicsServer3D.body_get_shape(body, i)
		var data: Dictionary = PhysicsServer3D.shape_get_data(shape)
		data["heights"] = ForestRules.without_gaps(data["heights"], data["width"])
		PhysicsServer3D.shape_set_data(shape, data)


## Waits for the rest of the reading when the door is opened early.
func _scene(path: String) -> PackedScene:
	if _scenes[path] == null:
		_scenes[path] = ResourceLoader.load_threaded_get(path)
	return _scenes[path]


## The broken trees.
func save_state() -> Array:
	return _saved_trees if forest == null else _trees().save_state()


func load_state(trees: Array) -> void:
	_saved_trees = trees
	if forest != null:
		_trees().load_state(trees)


func _trees() -> ThinTrees:
	return forest.get_node("ThinTrees")


## Lower graphics levels change to the simpler trees nearer to the player. Trees and stones are seen as far
## as ever, ferns only near the player.
func _set_tree_detail(detail: float) -> void:
	var assets: Terrain3DAssets = (forest.get_node("Terrain") as Terrain3D).assets
	for id: int in assets.get_mesh_count():
		var mesh: Terrain3DMeshAsset = assets.get_mesh_asset(id)
		var made: Array = _ranges.get_or_add(mesh, [mesh.lod0_range, mesh.lod1_range])
		if mesh.last_lod > 0 or mesh.name.begins_with("fern"):
			mesh.lod0_range = made[0] * detail
		if mesh.last_lod > 1:
			mesh.lod1_range = made[1] * detail


## Outside is anywhere beyond the course's walls.
func _player_outside() -> bool:
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	return player != null and (player.global_position.x < global_position.x - 0.3
		or absf(player.global_position.z) > absf(global_position.x) + 0.3)
