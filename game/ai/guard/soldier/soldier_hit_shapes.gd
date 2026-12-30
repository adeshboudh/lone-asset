class_name SoldierHitShapes
extends Node3D
## What bullets hit on a soldier: one shape per body part, made from the model with helmet and gear, following the
## bones. The guard's own shapes are only for walking.
## hit_shapes.tscn is made by arena/guard_post/build_hit_shapes.tscn; run that again after changing the model or clothes.

var _skeleton: Skeleton3D
var _parts: Array[HitPart] = []
var _bones: PackedInt32Array = []


func follow(skeleton: Skeleton3D, modifier: SkeletonModifier3D, guard: Guard) -> void:
	_skeleton = skeleton
	for part: HitPart in get_children():
		part.guard = guard
		_parts.append(part)
		_bones.append(skeleton.find_bone(part.bone))
		guard.hit_bodies.append(part.get_rid())
	_place()
	# The pose with everything added to it, once per drawn frame. The parts stay there until the next one, although
	# the guard walks on in between: the player aims at what was drawn.
	modifier.modification_processed.connect(_place)


func _place() -> void:
	for i: int in _parts.size():
		_parts[i].global_transform = _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[i])
