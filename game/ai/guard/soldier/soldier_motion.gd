class_name SoldierMotion
extends SkeletonModifier3D
## Motion added on top of a soldier's clips: the jolt of a hit, and the lean and turning head of a search.
## The rifle is not part of the skeleton, so its Kick node is moved along with the chest.

const CHEST: StringName = &"Bone.003"
const HEAD: StringName = &"Bone.005"

var settings: SoldierMotionSettings
## Child of the animated rifle node that carries the rifle's meshes.
var rifle_kick: Node3D
var searching: bool = false

var _jolt: Vector3 = Vector3.ZERO
var _jolt_speed: Vector3 = Vector3.ZERO
var _search_weight: float = 0.0
var _time: float = randf() * 10.0


## `direction`: the way the bullet flew, in the world.
func hit(direction: Vector3, degrees: float) -> void:
	var local: Vector3 = get_skeleton().global_basis.orthonormalized().inverse() * direction
	_jolt_speed += SoldierRules.kick(SoldierRules.flinch(local, degrees), settings.hit_recovery_rate)


## Degrees the upper body is thrown right now.
func jolt_deg() -> float:
	return _jolt.length()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var sprung: Array[Vector3] = SoldierRules.settle(_jolt, _jolt_speed, settings.hit_recovery_rate, delta)
	_jolt = sprung[0].limit_length(settings.hit_max_deg)
	_jolt_speed = sprung[1]
	_search_weight = move_toward(_search_weight, 1.0 if searching else 0.0, delta / maxf(settings.posture_blend_s, 0.01))
	if _search_weight <= 0.0 and _jolt.length() < 0.05:
		rifle_kick.transform = Transform3D.IDENTITY
		return
	_time += delta
	var ease_in: float = smoothstep(0.0, 1.0, _search_weight)
	var chest: int = skeleton.find_bone(CHEST)
	var before: Transform3D = skeleton.get_bone_global_pose(chest)
	# The soldier faces +Z, so a turn about +X leans forward.
	var turn: Basis = _basis_of(_jolt) * Basis(Vector3.RIGHT, deg_to_rad(settings.lean_deg * ease_in))
	var after: Transform3D = Transform3D(turn * before.basis, before.origin)
	skeleton.set_bone_global_pose(chest, after)
	var rifle: Transform3D = (rifle_kick.get_parent() as Node3D).transform
	rifle_kick.transform = rifle.affine_inverse() * after * before.affine_inverse() * rifle
	# The head snaps a little further than the body, and stays level while leaning.
	var head: int = skeleton.find_bone(HEAD)
	var pose: Transform3D = skeleton.get_bone_global_pose(head)
	var look: float = SoldierRules.head_sweep(_time, settings.look_period_s, settings.look_deg) * ease_in
	var nod: Basis = _basis_of(_jolt * 0.5) * Basis(Vector3.UP, deg_to_rad(look)) \
		* Basis(Vector3.RIGHT, deg_to_rad(-settings.lean_deg * ease_in))
	skeleton.set_bone_global_pose(head, Transform3D(nod * pose.basis, pose.origin))


func _basis_of(turn_deg: Vector3) -> Basis:
	var angle: float = turn_deg.length()
	return Basis(turn_deg / angle, deg_to_rad(angle)) if angle > 0.001 else Basis.IDENTITY
