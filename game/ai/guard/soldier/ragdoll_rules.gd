class_name RagdollRules
extends RefCounted
## The maths of a falling body.


## Push (x) and knee speed (y) for a hit in this zone.
static func push_and_buckle(zone: StringName, settings: SoldierRagdollSettings) -> Vector2:
	match zone:
		&"head":
			return Vector2(settings.head_push, settings.head_buckle)
		&"limb":
			return Vector2(settings.limb_push, settings.limb_buckle)
	return Vector2(settings.torso_push, settings.torso_buckle)


## Joint damping this long after death: the muscles let go.
static func damping(age_s: float, settings: SoldierRagdollSettings) -> float:
	return lerpf(settings.stiff_damp, settings.limp_damp, clampf(age_s / maxf(settings.limp_after_s, 0.01), 0.0, 1.0))


## Resistance of the big joints this long after death.
static func muscle(age_s: float, settings: SoldierRagdollSettings) -> float:
	return lerpf(settings.muscle_start, settings.muscle_limp, clampf(age_s / maxf(settings.limp_after_s, 0.01), 0.0, 1.0))


## Index of the segment (pairs of points) nearest to a point.
static func nearest_segment(point: Vector3, segments: Array[PackedVector3Array]) -> int:
	var best: int = 0
	var best_distance: float = INF
	for i: int in segments.size():
		var near: Vector3 = Geometry3D.get_closest_point_to_segment(point, segments[i][0], segments[i][1])
		if near.distance_squared_to(point) < best_distance:
			best_distance = near.distance_squared_to(point)
			best = i
	return best


## The axis an elbow or knee bends about, from how it is bent now; `fallback` when it is (nearly) straight.
static func hinge_axis(upper: Vector3, lower: Vector3, fallback: Vector3) -> Vector3:
	var axis: Vector3 = upper.normalized().cross(lower.normalized())
	return axis.normalized() if axis.length() > 0.17 else fallback.normalized()


## How a body part is turned from standing straight, seen from the part it hangs on: x = degrees bent forward,
## y = degrees to the left, z = degrees twisted. `turn` is in the soldier's own axes (left +X, up +Y, forward +Z);
## `rest` is where the part points when standing: UP for spine and neck, DOWN for legs.
static func bend(turn: Basis, rest: Vector3) -> Vector3:
	var points: Vector3 = (turn * rest).normalized()
	var twist: Quaternion = (Basis(_arc(rest, points)).inverse() * turn).get_rotation_quaternion()
	return Vector3(rad_to_deg(atan2(points.z, points.y * rest.y)), rad_to_deg(asin(clampf(points.x, -1.0, 1.0))),
			rad_to_deg(2.0 * atan2(twist.y, twist.w)) if twist.w >= 0.0 else rad_to_deg(2.0 * atan2(-twist.y, -twist.w)))


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	# Straight back over: bend forward, not to a random side.
	return Quaternion(from, to) if from.dot(to) > -0.999 else Quaternion(Vector3.RIGHT, PI)
