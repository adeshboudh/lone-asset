class_name FallingTree
extends RigidBody3D
## The upper part of a thin tree that broke (ThinTrees). It tips over its stump, tears off, falls and is then only a
## picture: nobody trips over it and bullets pass.

signal came_to_rest

## Seconds without movement after which it lies still.
const STILL_S: float = 0.4
const STILL_SPEED: float = 0.08
## Metres from which the picture is no longer drawn.
const SEEN_M: float = 160.0
const DENSITY: float = 700.0
const LANDED_LEAN_DEG: float = 45.0
## Branches dig in: a tree on the ground neither rolls nor slides away.
const LYING_DAMP: float = 7.0

var _settings: TreePhysics
var _hinge: PinJoint3D
var _age: float = 0.0
var _still: float = 0.0
var _landed: bool = false
var _middle: Vector3


static func picture(mesh: Mesh, place: Transform3D) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.transform = place
	part.visibility_range_end = SEEN_M
	return part


## `size` scales the picture and the shapes; a body itself must not be scaled.
func setup(mesh: Mesh, size: float, tree_height: float, settings: TreePhysics) -> void:
	_settings = settings
	collision_layer = 0
	collision_mask = 1
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	angular_damp = 0.4
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 1.0
	physics_material_override.rough = true
	mass = 25.0 * size * size
	add_child(picture(mesh, Transform3D.IDENTITY.scaled(Vector3.ONE * size)))
	# The branches hold the trunk a little above the ground.
	var length: float = tree_height * size
	var crown: CapsuleShape3D = CapsuleShape3D.new()
	crown.radius = 0.2 * size
	crown.height = length * 0.6
	_add_shape(crown, length * 0.42)
	var trunk: CapsuleShape3D = CapsuleShape3D.new()
	trunk.radius = 0.07 * size
	trunk.height = length * 0.4
	_add_shape(trunk, length * 0.22)
	_middle = Vector3.UP * length * 0.42


## Call once it is in place.
func start(push: Vector3) -> void:
	_hinge = PinJoint3D.new()
	add_child(_hinge)
	_hinge.node_a = _hinge.get_path_to(self)
	var axis: Vector3 = Vector3.UP.cross(push).normalized()
	angular_velocity = axis * _settings.tip_speed
	linear_velocity = angular_velocity.cross(global_basis * center_of_mass)
	body_entered.connect(_on_touched)


func _add_shape(shape: Shape3D, height: float) -> void:
	var node: CollisionShape3D = CollisionShape3D.new()
	node.shape = shape
	node.position.y = height
	add_child(node)


func _physics_process(delta: float) -> void:
	_age += delta
	if _hinge != null and TreeRules.lean_deg(global_basis) > _settings.tear_angle_deg:
		_tear_off()
	_still = _still + delta if linear_velocity.length() < STILL_SPEED and angular_velocity.length() < STILL_SPEED else 0.0
	if _still > STILL_S or _age > _settings.longest_fall_s:
		_rest()


func _tear_off() -> void:
	_hinge.queue_free()
	_hinge = null


func _on_touched(_other: Node) -> void:
	if TreeRules.lean_deg(global_basis) > LANDED_LEAN_DEG:
		_land()


## Everybody around hears it hit the ground.
func _land() -> void:
	if _landed:
		return
	_landed = true
	angular_damp = LYING_DAMP
	linear_damp = LYING_DAMP
	var at: Vector3 = to_global(_middle)
	Audio.play_3d(&"tree_fall", at, &"SFX", 3.0)
	NoiseSystem.emit_noise(NoiseEvent.TREE_FALL, at, _settings.fall_noise_m)


func _rest() -> void:
	_land()
	if _hinge != null:
		_tear_off()
	set_physics_process(false)
	freeze = true
	contact_monitor = false
	collision_mask = 0
	came_to_rest.emit()
