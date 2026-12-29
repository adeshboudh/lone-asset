class_name ImpactShards
extends Node3D
## Solid chips knocked out of a wall. Each is a small physics body, so it flies, bounces and comes to rest on
## whatever is below. A fixed number is reused; idle ones are frozen and hidden.

const COUNT: int = 24
const LIFE_S: float = 4.0
const SIZE_M: float = 0.022
const WORLD_LAYER: int = 1

var _shards: Array[RigidBody3D] = []
var _left_s: PackedFloat32Array = []
var _next: int = 0


func _ready() -> void:
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = SIZE_M * 0.5
	var bouncy: PhysicsMaterial = PhysicsMaterial.new()
	bouncy.bounce = 0.35
	bouncy.friction = 0.8
	for i: int in COUNT:
		var shard: RigidBody3D = RigidBody3D.new()
		shard.top_level = true
		shard.collision_layer = 0
		shard.collision_mask = WORLD_LAYER
		shard.continuous_cd = true
		shard.mass = 0.01
		shard.angular_damp = 4.0
		shard.physics_material_override = bouncy
		var collision: CollisionShape3D = CollisionShape3D.new()
		collision.shape = shape
		shard.add_child(collision)
		var chip: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(1.0, 0.45, 0.7) * SIZE_M * randf_range(0.6, 1.3)
		box.material = StandardMaterial3D.new()
		chip.mesh = box
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.add_child(chip)
		add_child(shard)
		_shards.append(shard)
		_left_s.append(0.0)
		_rest(i)


func _physics_process(delta: float) -> void:
	for i: int in COUNT:
		if _left_s[i] <= 0.0:
			continue
		_left_s[i] -= delta
		if _left_s[i] <= 0.0:
			_rest(i)


func throw(count: int, color: Color, speed: float, point: Vector3, direction: Vector3) -> void:
	for n: int in count:
		var shard: RigidBody3D = _shards[_next]
		var chip: MeshInstance3D = shard.get_child(1)
		((chip.mesh as BoxMesh).material as StandardMaterial3D).albedo_color = color.darkened(randf_range(0.1, 0.4))
		_left_s[_next] = LIFE_S * randf_range(0.7, 1.0)
		_next = (_next + 1) % COUNT
		shard.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), point + direction * SIZE_M)
		shard.freeze = false
		shard.show()
		var spread: Vector3 = Vector3(randfn(0.0, 0.4), randfn(0.0, 0.4), randfn(0.0, 0.4))
		shard.linear_velocity = (direction + spread).normalized() * speed * randf_range(0.4, 1.0)
		shard.angular_velocity = spread * 40.0


func flying() -> Array[RigidBody3D]:
	return _shards.filter(func(shard: RigidBody3D) -> bool: return shard.visible)


func _rest(i: int) -> void:
	_shards[i].freeze = true
	_shards[i].hide()
