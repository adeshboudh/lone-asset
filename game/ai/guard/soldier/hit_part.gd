class_name HitPart
extends StaticBody3D
## One part of a soldier that bullets can hit. It passes the hit on to the guard, with the zone it stands for.

@export var bone: StringName
@export var zone: StringName = HitZoneTable.DEFAULT_ZONE

var guard: Guard


## Same shape as Guard.take_hit.
func take_hit(damage: float, hit_point: Vector3, hit_distance: float, shooter: Node = null,
		direction: Vector3 = Vector3.ZERO) -> void:
	guard.take_hit(damage, hit_point, hit_distance, shooter, direction, zone)
