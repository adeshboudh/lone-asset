class_name Undergrowth
extends Node3D
## Ferns, grass and small firs give way to whoever walks through them. Brushing against a fern or a small fir rustles;
## guards hear it when it is the player. The shaders bend the plants, this node tells them where people are.

const SETTINGS: TreePhysics = preload("res://data/world/tree_physics.tres")
## As many people as the shaders know (bend.gdshaderinc).
const MAX_WALKERS: int = 4
const BODY_RADIUS_M: float = 0.3


class Walker:
	var body: Node3D
	var touching: PackedInt32Array = PackedInt32Array()
	var last_place: Vector3
	var pause_s: float = 0.0


## Foot and, in w, radius of every plant that rustles. Written by arena/forest/build_forest.gd.
@export var plants: PackedVector4Array
@export var materials: Array[ShaderMaterial] = []
## The needles of the large firs, which sway but do not give way.
@export var needles: ShaderMaterial

## Seconds the wind has blown. The shaders do not use Godot's own clock, see bend.gdshaderinc.
var _wind_time: float = 0.0
var _cells: Dictionary = {}
var _walkers: Array[Walker] = []


func _ready() -> void:
	_cells = TreeRules.grid(plants)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_wind_time += delta
	needles.set_shader_parameter(&"wind_time", _wind_time)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"wind_time", _wind_time)


func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_find_walkers()
	var places: PackedVector4Array = PackedVector4Array()
	for walker: Walker in _walkers:
		_step(walker, delta)
		if places.size() < MAX_WALKERS:
			var at: Vector3 = walker.body.global_position
			places.append(Vector4(at.x, at.y, at.z, SETTINGS.push_radius_m))
	places.resize(MAX_WALKERS)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter(&"walkers", places)


## The player first, then the living guards near the player, nearest first.
func _find_walkers() -> void:
	var player: Controller = get_tree().get_first_node_in_group(&"player") as Controller
	var near: Array[Node3D] = []
	if player != null:
		near.append(player)
		var guards: Array[Node3D] = []
		for node: Node in get_tree().get_nodes_in_group(&"guards"):
			var guard: Guard = node as Guard
			if guard != null and not guard.is_dead \
					and guard.global_position.distance_to(player.global_position) < SETTINGS.walkers_within_m:
				guards.append(guard)
		guards.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return a.global_position.distance_squared_to(player.global_position) \
				< b.global_position.distance_squared_to(player.global_position))
		near.append_array(guards)
	var known: Dictionary = {}
	for walker: Walker in _walkers:
		if is_instance_valid(walker.body):
			known[walker.body] = walker
	_walkers.clear()
	for body: Node3D in near:
		var walker: Walker = known.get(body)
		if walker == null:
			walker = Walker.new()
			walker.body = body
			walker.last_place = body.global_position
		_walkers.append(walker)


func _step(walker: Walker, delta: float) -> void:
	var feet: Vector3 = walker.body.global_position
	var speed: float = Vector2(feet.x - walker.last_place.x, feet.z - walker.last_place.z).length() / delta
	walker.last_place = feet
	walker.pause_s -= delta
	if speed < SETTINGS.rustle_min_speed or walker.pause_s > 0.0:
		return
	var now: PackedInt32Array = TreeRules.touched(feet, BODY_RADIUS_M, plants, _cells)
	var fresh: bool = false
	for i: int in now:
		fresh = fresh or not walker.touching.has(i)
	walker.touching = now
	if fresh:
		walker.pause_s = SETTINGS.rustle_pause_s
		_rustle(walker.body)


func _rustle(body: Node3D) -> void:
	var step: StringName = NoiseEvent.FOOTSTEP_WALK
	var player: Controller = body as Controller
	if player != null:
		step = NoiseRules.footstep_type(player.is_crouched, player.is_sprinting)
		NoiseSystem.emit_noise(NoiseEvent.RUSTLE, body.global_position, NoiseSystem.profiles.rustle_radius(step), body)
	var volume_db: float = {NoiseEvent.FOOTSTEP_CROUCH: -16.0, NoiseEvent.FOOTSTEP_WALK: -9.0}.get(step, -4.0)
	Audio.play_3d(&"rustle", body.global_position + Vector3.UP * 0.4, &"SFX", volume_db, body)
