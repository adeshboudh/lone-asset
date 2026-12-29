class_name SoldierRagdoll
extends Node3D
## A killed soldier's body, moved by the physics engine from the pose it died in. Eleven parts held together by
## joints drive the skeleton; once it lies still they are removed and the pose stays.

## [bone, parent part, joint's bone, far end (bone, or offset from the joint in the rest pose), radius, mass, joint,
## how far an elbow or knee bends (degrees)]
const PARTS: Array = [
	[&"Bone", -1, &"Bone.002", Vector3(0.0, -0.2, 0.03), 0.14, 14.0, &"", 0.0],
	[&"Bone.003", 0, &"Bone.002", Vector3(0.0, 0.3, 0.0), 0.15, 22.0, &"", 0.0],
	[&"Bone.005", 1, &"Bone.004", Vector3(0.0, 0.2, 0.05), 0.11, 5.0, &"", 0.0],
	[&"Bone.013", 1, &"Bone.013", &"Bone.014", 0.055, 3.0, &"", 0.0],
	[&"Bone.014", 3, &"Bone.014", &"Bone.017", 0.045, 2.5, &"elbow", 140.0],
	[&"Bone.036", 1, &"Bone.036", &"Bone.037", 0.055, 3.0, &"", 0.0],
	[&"Bone.037", 5, &"Bone.037", &"Bone.040", 0.045, 2.5, &"elbow", 140.0],
	[&"Bone.007", 0, &"Bone.007", &"Bone.008", 0.08, 8.0, &"", 0.0],
	[&"Bone.008", 7, &"Bone.008", &"Bone.009", 0.06, 5.0, &"knee", 135.0],
	[&"Bone.010", 0, &"Bone.010", &"Bone.011", 0.08, 8.0, &"", 0.0],
	[&"Bone.011", 9, &"Bone.011", &"Bone.012", 0.06, 5.0, &"knee", 135.0],
]
## What a living joint allows, in degrees from standing straight: part -> [least and most (forward, left, twist),
## share of the muscles' work the part itself takes; the rest acts on its parent]. The spine is stiffer than a bare
## one: the soldier wears a plate carrier.
const HUMAN: Dictionary[int, Array] = {
	1: [Vector3(-10.0, -15.0, -15.0), Vector3(30.0, 15.0, 15.0), 0.45],
	2: [Vector3(-25.0, -25.0, -35.0), Vector3(35.0, 25.0, 35.0), 0.9],
	7: [Vector3(-12.0, -15.0, -25.0), Vector3(95.0, 35.0, 25.0), 0.6],
	9: [Vector3(-12.0, -35.0, -25.0), Vector3(95.0, 15.0, 25.0), 0.6],
}
## Upper arms: part -> natural middle of its reach. The arm does not go behind the back or through the neck.
const ARMS: Dictionary[int, Vector3] = {3: Vector3(0.45, -0.6, 0.6), 5: Vector3(-0.45, -0.6, 0.6)}
const ARM_REACH_DEG: float = 75.0
const ARM_TWIST_DEG: float = 60.0
## Bones between two parts, which take half of the bend so that spine and neck curve instead of breaking at one
## place: [bone, lower part, upper part].
const BETWEEN: Array = [[&"Bone.002", 0, 1], [&"Bone.004", 1, 2]]
## Parts a bullet can push, by hit zone. A torso hit must not push the light arms in front of it.
const PUSHED: Dictionary[StringName, Array] = {&"head": [2], &"torso": [0, 1], &"limb": [7, 8, 9, 10]}
## World only: a body neither blocks nor is hit by anybody.
const MASK: int = 1

var settings: SoldierRagdollSettings
var at_rest: bool = false

var _skeleton: Skeleton3D
var _bodies: Array[RigidBody3D] = []
## Bone pose relative to its body.
var _bones: Array[Transform3D] = []
var _rifle: RigidBody3D
## Points to the soldier's left; knees and hips bend about it.
var _side: Vector3 = Vector3.RIGHT
var _buckle: float = 0.0
var _age: float = 0.0
var _still: float = 0.0


## Call once, after adding to the tree. `velocity`: how the soldier was moving. `push`: the way the bullet flew;
## zero = just drop.
func fall(skeleton: Skeleton3D, rifle: Node3D, velocity: Vector3, push: Vector3, hit_at: Vector3, zone: StringName) -> void:
	_skeleton = skeleton
	_side = skeleton.global_basis.x.normalized()
	var material: PhysicsMaterial = PhysicsMaterial.new()
	material.friction = settings.friction
	var ends: Array[PackedVector3Array] = []
	for part: Array in PARTS:
		ends.append(_ends(part))
		var body: RigidBody3D = _body(part[5], material)
		var along: Vector3 = ends.back()[1] - ends.back()[0]
		body.global_transform = Transform3D(_basis_along(along), (ends.back()[0] + ends.back()[1]) * 0.5)
		var shape: CapsuleShape3D = CapsuleShape3D.new()
		shape.radius = part[4]
		shape.height = maxf(along.length() + part[4], part[4] * 2.0)
		_shape(body, shape, Vector3.ZERO)
		body.linear_velocity = velocity
		body.linear_damp = 0.1
		_bodies.append(body)
		_bones.append(body.global_transform.affine_inverse() * _bone(part[0]))
	for i: int in PARTS.size():
		if PARTS[i][1] >= 0:
			_join(i, ends)
	_drop(rifle, velocity, material)
	var strength: Vector2 = RagdollRules.push_and_buckle(zone, settings)
	if push != Vector3.ZERO:
		var parts: Array = PUSHED.get(zone, PUSHED[&"torso"])
		var candidates: Array[PackedVector3Array] = []
		for i: int in parts:
			candidates.append(ends[i])
		var hit: int = parts[RagdollRules.nearest_segment(hit_at, candidates)]
		var body: RigidBody3D = _bodies[hit]
		var arm: Vector3 = (hit_at - body.global_position).limit_length(0.15)
		# Set as speeds: an impulse would be lost when a speed is set in the same frame.
		var kick: Vector3 = push.normalized() * strength.x / body.mass
		body.linear_velocity += kick
		body.angular_velocity += arm.cross(kick) / 0.04
	_buckle = strength.y
	_bodies[1].angular_velocity += Vector3.UP * randf_range(-1.0, 1.0) * settings.random_turn


func _physics_process(delta: float) -> void:
	if at_rest or _bodies.is_empty():
		return
	_age += delta
	var damping: float = RagdollRules.damping(_age, settings)
	if _age < settings.buckle_s:
		_bend_knees()
	_tense(delta)
	var speeds: float = 0.0
	for body: RigidBody3D in _bodies:
		body.angular_damp = damping
		body.linear_damp = 0.1
		if body.linear_velocity.length() > settings.top_speed:
			body.linear_velocity = body.linear_velocity.limit_length(settings.top_speed)
		if body.angular_velocity.length() > settings.top_turn:
			body.angular_velocity = body.angular_velocity.limit_length(settings.top_turn)
		speeds += body.linear_velocity.length()
	# Nearly still on the ground: calm down instead of trembling against the joints.
	if _age > settings.limp_after_s and speeds / _bodies.size() < settings.calm_speed:
		for body: RigidBody3D in _bodies:
			body.linear_damp = settings.calm_damp
			body.angular_damp = settings.calm_damp
	_still = _still + delta if speeds / _bodies.size() < settings.rest_speed else 0.0
	if _still >= settings.rest_s or _age >= settings.longest_s:
		_follow()
		at_rest = true
		_rifle.freeze = true
		for body: RigidBody3D in _bodies:
			body.queue_free()
		_bodies.clear()


## The resistance of muscles and gear: big joints turn slowly, more so at first. How far they turn is up to the joints.
func _tense(delta: float) -> void:
	var tone: float = 1.0 - exp(-RagdollRules.muscle(_age, settings) * delta)
	for part: int in HUMAN:
		var child: RigidBody3D = _bodies[part]
		var parent: RigidBody3D = _bodies[PARTS[part][1]]
		var change: Vector3 = (parent.angular_velocity - child.angular_velocity) * tone
		child.angular_velocity += change * HUMAN[part][2]
		parent.angular_velocity -= change * (1.0 - HUMAN[part][2])


## How a part is turned in the world, compared with standing straight.
func _turn(part: int) -> Basis:
	return (_bodies[part].global_basis * _bones[part].basis * _rest(PARTS[part][0]).basis.inverse()).orthonormalized()


func _rest(bone: StringName) -> Transform3D:
	return _skeleton.get_bone_global_rest(_skeleton.find_bone(bone))


## Thighs swing forward and shins back at least this fast, or the body would topple over on stiff legs.
func _bend_knees() -> void:
	for i: int in PARTS.size():
		if PARTS[i][6] == &"knee":
			var shin: RigidBody3D = _bodies[i]
			var thigh: RigidBody3D = _bodies[PARTS[i][1]]
			if -RagdollRules.bend(_turn(PARTS[i][1]).inverse() * _turn(i), Vector3.DOWN).x > settings.buckle_to_deg:
				continue
			shin.angular_velocity += _side * maxf(_buckle - shin.angular_velocity.dot(_side), 0.0)
			thigh.angular_velocity -= _side * maxf(_buckle + thigh.angular_velocity.dot(_side), 0.0)


func _process(_delta: float) -> void:
	if not at_rest:
		_follow()


## The bones go where the parts are, parents first.
func _follow() -> void:
	var inside: Transform3D = _skeleton.global_transform.affine_inverse()
	for i: int in _bodies.size():
		var bone: Transform3D = inside * _bodies[i].get_global_transform_interpolated() * _bones[i]
		for half: Array in BETWEEN:
			if half[2] == i:
				var at: int = _skeleton.find_bone(half[0])
				var lower: Quaternion = _turn(half[1]).get_rotation_quaternion()
				var middle: Basis = inside.basis * Basis(lower.slerp(_turn(i).get_rotation_quaternion(), 0.5)) * _rest(half[0]).basis
				_skeleton.set_bone_global_pose(at, Transform3D(middle.orthonormalized(), _skeleton.get_bone_global_pose(at).origin))
		_skeleton.set_bone_global_pose(_skeleton.find_bone(PARTS[i][0]), bone.orthonormalized())


# --- Building -----------------------------------------------------------------------------------------

func _bone(bone: StringName) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))


## Both ends of a part, in the world.
func _ends(part: Array) -> PackedVector3Array:
	var from: Vector3 = _bone(part[2]).origin
	if part[3] is StringName:
		return PackedVector3Array([from, _bone(part[3]).origin])
	var rest: Basis = _skeleton.get_bone_global_rest(_skeleton.find_bone(part[0])).basis
	return PackedVector3Array([from, from + _bone(part[0]).basis * rest.inverse() * (part[3] as Vector3)])


func _body(mass: float, material: PhysicsMaterial) -> RigidBody3D:
	var body: RigidBody3D = RigidBody3D.new()
	body.mass = mass
	body.physics_material_override = material
	body.collision_layer = 0
	body.collision_mask = MASK
	body.angular_damp = settings.stiff_damp
	add_child(body)
	return body


func _shape(body: RigidBody3D, shape: Shape3D, at: Vector3) -> void:
	var node: CollisionShape3D = CollisionShape3D.new()
	node.shape = shape
	node.position = at
	body.add_child(node)


## Joints are made in the pose the soldier died in, so nothing snaps into place.
func _join(i: int, ends: Array[PackedVector3Array]) -> void:
	var parent: int = PARTS[i][1]
	var along: Vector3 = ends[i][1] - ends[i][0]
	var limit: float = PARTS[i][7]
	var child: RigidBody3D = _bodies[i]
	var place: Transform3D = child.global_transform
	var standing: Basis = _turn(parent)
	var joint: Joint3D
	var frame: Basis = standing
	# The solver counts from the pose a joint is made in, so parts are put straight for a moment.
	if HUMAN.has(i):
		joint = _human_joint(HUMAN[i][0], HUMAN[i][1], PARTS[i][1] == 0 and i > 1)
		_pose(i, standing, ends[i][0])
	elif ARMS.has(i):
		var cone: ConeTwistJoint3D = ConeTwistJoint3D.new()
		cone.swing_span = deg_to_rad(ARM_REACH_DEG)
		cone.twist_span = deg_to_rad(ARM_TWIST_DEG)
		joint = cone
		var hanging: Vector3 = _rest(PARTS[i][3]).origin - _rest(PARTS[i][2]).origin
		_pose(i, standing * Basis(Quaternion(hanging.normalized(), ARMS[i].normalized())), ends[i][0])
		# It twists about X.
		var y_along: Basis = _basis_along(standing * ARMS[i])
		frame = Basis(y_along.y, y_along.z, y_along.x)
	else:
		var upper: Vector3 = ends[parent][1] - ends[parent][0]
		var forward: Vector3 = _skeleton.global_basis.z
		var straight: Vector3 = upper.cross(forward if PARTS[i][6] == &"elbow" else -forward)
		var axis: Vector3 = RagdollRules.hinge_axis(upper, along, straight)
		var bent: float = upper.signed_angle_to(along, axis)
		var hinge: HingeJoint3D = HingeJoint3D.new()
		hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
		# The engine counts the angle the other way round: bending further is negative, straightening positive.
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, minf(bent - deg_to_rad(limit), 0.0))
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, maxf(bent, 0.0))
		joint = hinge
		# It turns about Z.
		var y_axis: Basis = _basis_along(axis)
		frame = Basis(y_axis.z, y_axis.x, y_axis.y)
	add_child(joint)
	joint.global_transform = Transform3D(frame, ends[i][0])
	joint.node_a = joint.get_path_to(_bodies[parent])
	joint.node_b = joint.get_path_to(child)
	child.global_transform = place


## Turns a part about its joint to a pose given as in _turn.
func _pose(part: int, turn: Basis, about: Vector3) -> void:
	var body: RigidBody3D = _bodies[part]
	var move: Basis = turn * _turn(part).inverse()
	body.global_transform = Transform3D(move * body.global_basis, about + move * (body.global_position - about))


## A joint that bends forward about X, twists about Y and leans about Z, each within its own limits (degrees).
func _human_joint(least: Vector3, most: Vector3, hangs: bool) -> Generic6DOFJoint3D:
	var joint: Generic6DOFJoint3D = Generic6DOFJoint3D.new()
	var low: int = Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT
	var high: int = Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT
	# The engine counts angles the other way round (see the knees); leaning left is already a negative turn about Z.
	# A leg hangs down, so moving it forward or left turns it the opposite way from a spine.
	if hangs:
		var swapped: Vector3 = least
		least = Vector3(-most.x, -most.y, least.z)
		most = Vector3(-swapped.x, -swapped.y, most.z)
	joint.set_param_x(low, deg_to_rad(-most.x))
	joint.set_param_x(high, deg_to_rad(-least.x))
	joint.set_param_y(low, deg_to_rad(-most.z))
	joint.set_param_y(high, deg_to_rad(-least.z))
	joint.set_param_z(low, deg_to_rad(least.y))
	joint.set_param_z(high, deg_to_rad(most.y))
	return joint


## The rifle leaves the hands and falls by itself.
func _drop(rifle: Node3D, velocity: Vector3, material: PhysicsMaterial) -> void:
	_rifle = _body(3.5, material)
	_rifle.angular_damp = 0.5
	_rifle.global_transform = rifle.global_transform.orthonormalized()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.05, 0.14, 0.85)
	_shape(_rifle, box, Vector3(0.0, -0.04, 0.13))
	rifle.reparent(_rifle)
	_rifle.linear_velocity = velocity
	_rifle.angular_velocity = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * settings.random_turn


static func _basis_along(y: Vector3) -> Basis:
	var up: Vector3 = y.normalized()
	var x: Vector3 = up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, up, x.cross(up))
