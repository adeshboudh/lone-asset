class_name ThinTrees
extends StaticBody3D
## The trunks too thin for cover: solid until enough bullets hit them, then they break and fall (FallingTree). One
## child shape for each tree; its size and turn are those of the tree Terrain3D draws, which is taken out of the
## picture when it breaks. Written by arena/forest/build_forest.gd.

const SETTINGS: TreePhysics = preload("res://data/world/tree_physics.tres")
const WHERE_M: float = 0.05

@export var terrain: Terrain3D
## Number of the tree's mesh in Terrain3D.
@export var mesh_id: int = 0
## Radius and height of a tree of size 1.
@export var trunk_radius: float = 0.05
@export var tree_height: float = 4.0
## Height at which the trunk breaks, at size 1. `broken` is the tree above it, `stump` what stays.
@export var break_height: float = 0.5
@export var broken: Mesh
@export var stump: Mesh
## Same order as the trees: what hides people from guards.
@export var crowns: CollisionObject3D

var falling_count: int:
	get:
		return _falling.size()

## Tree -> damage taken so far.
var _damage: Dictionary = {}
## Broken trees: tree -> direction it falls.
var _pushed: Dictionary = {}
## Tree -> where its upper part came to rest.
var _lying: Dictionary = {}
var _falling: Dictionary = {}
var _waiting: Array[int] = []
## Stumps and falling trees are children too, after the trees.
@onready var _count: int = get_child_count()


func tree_count() -> int:
	return _count


func is_broken(tree: int) -> bool:
	return _pushed.has(tree)


## A bullet hit shape number `shape`, flying in `direction`.
func take_shot(shape: int, damage: float, direction: Vector3) -> void:
	var tree: int = (shape_owner_get_owner(shape_find_owner(shape)) as Node).get_index()
	if is_broken(tree):
		return
	_damage[tree] = _damage.get(tree, 0.0) + damage
	if _damage[tree] >= TreeRules.strength(_shape(tree).radius, SETTINGS.strength_per_cm2):
		break_tree(tree, direction)


## Breaks a tree and lets it fall along `direction`. Explosions can call this too.
func break_tree(tree: int, direction: Vector3) -> void:
	if is_broken(tree):
		return
	_pushed[tree] = TreeRules.fall_direction(direction)
	if _falling.size() < SETTINGS.max_falling:
		_fall(tree)
	else:
		_waiting.append(tree)


## Foot of the tree with its turn, without its size.
func tree_transform(tree: int) -> Transform3D:
	var trunk: CollisionShape3D = get_child(tree)
	return trunk.global_transform.translated_local(Vector3.DOWN * _shape(tree).height * 0.5)


func _shape(tree: int) -> CylinderShape3D:
	return (get_child(tree) as CollisionShape3D).shape


func _size(tree: int) -> float:
	return _shape(tree).radius / trunk_radius


func _fall(tree: int) -> void:
	var foot: Transform3D = tree_transform(tree)
	var size: float = _size(tree)
	_take_down(tree)
	var body: FallingTree = FallingTree.new()
	body.setup(broken, size, tree_height, SETTINGS)
	add_child(body)
	body.global_transform = foot.translated_local(Vector3.UP * break_height * size)
	body.start(_pushed[tree])
	_falling[tree] = body
	body.came_to_rest.connect(_on_rest.bind(tree))
	Audio.play_3d(&"tree_crack", body.global_position, &"SFX", 2.0)


func _on_rest(tree: int) -> void:
	_lying[tree] = (_falling[tree] as Node3D).global_transform
	_falling.erase(tree)
	if not _waiting.is_empty():
		_fall(_waiting.pop_front())


## Takes the standing tree away and leaves its stump.
func _take_down(tree: int) -> void:
	(get_child(tree) as CollisionShape3D).set_deferred(&"disabled", true)
	(crowns.get_child(tree) as CollisionShape3D).set_deferred(&"disabled", true)
	var foot: Transform3D = tree_transform(tree)
	_erase_picture(foot.origin)
	add_child(FallingTree.picture(stump, foot.scaled_local(Vector3.ONE * _size(tree))))


## Terrain3D draws the trees from lists: region -> mesh -> cell -> [transforms, colours, changed].
func _erase_picture(foot: Vector3) -> void:
	var region: Terrain3DRegion = terrain.data.get_regionp(foot)
	if region == null:
		return
	var here: Vector3 = foot - Vector3(region.location.x, 0.0, region.location.y) * region.region_size * terrain.vertex_spacing
	var cells: Dictionary = region.instances.get(mesh_id, {})
	for cell: Vector2i in cells:
		var places: Array = cells[cell][0]
		for i: int in places.size():
			if (places[i] as Transform3D).origin.distance_to(here) > WHERE_M:
				continue
			var colors: PackedColorArray = cells[cell][1]
			places.remove_at(i)
			colors.remove_at(i)
			cells[cell] = [places, colors, true]
			terrain.instancer.update_mmis(mesh_id, region.location, false)
			return


# --- Checkpoints --------------------------------------------------------------------------------------

## Trees are saved by place, so that a forest that was made again does not lose the wrong ones.
func save_state() -> Array:
	var saved: Array = []
	for tree: int in _pushed:
		var entry: Dictionary = {
			"at": SaveRules.vector_to_array(tree_transform(tree).origin),
			"push": SaveRules.vector_to_array(_pushed[tree]),
		}
		if _lying.has(tree):
			var lying: Transform3D = _lying[tree]
			var turn: Quaternion = lying.basis.get_rotation_quaternion()
			entry["lies_at"] = SaveRules.vector_to_array(lying.origin)
			entry["turn"] = [turn.x, turn.y, turn.z, turn.w]
		saved.append(entry)
	return saved


## Trees that lay stay where they were; one that was still falling falls again.
func load_state(saved: Array) -> void:
	for entry: Dictionary in saved:
		var tree: int = _tree_at(SaveRules.array_to_vector(entry.get("at")))
		if tree < 0 or is_broken(tree):
			continue
		var push: Vector3 = SaveRules.array_to_vector(entry.get("push"))
		var turn: Array = entry.get("turn", [])
		if turn.size() != 4:
			break_tree(tree, push)
			continue
		_pushed[tree] = push
		_take_down(tree)
		var basis: Basis = Basis(Quaternion(turn[0], turn[1], turn[2], turn[3]).normalized())
		_lying[tree] = Transform3D(basis, SaveRules.array_to_vector(entry.get("lies_at")))
		add_child(FallingTree.picture(broken, (_lying[tree] as Transform3D).scaled_local(Vector3.ONE * _size(tree))))


func _tree_at(foot: Vector3) -> int:
	for tree: int in _count:
		if tree_transform(tree).origin.distance_to(foot) < WHERE_M:
			return tree
	return -1
