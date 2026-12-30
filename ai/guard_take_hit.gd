class_name GuardTakeHit
extends RefCounted
## Task 4 seam 1 (damage in): converts the sandbox raycast call shape
## `take_hit(damage, hit_point, hit_distance)` into a DamageInfo for
## HealthComponent.apply_damage. Hit zones are kept: the guard's collision
## shapes carry hit_zone metadata (head/torso/limb in guard.tscn), and the
## sandbox raycast passes only the impact point, so the zone is read back from
## the impact height against the guard's shape layout (body origin at the feet):
## head at/above 1.50 m, torso from 0.88 m, limb below that. The multipliers
## come from the project's HitZoneTable so tuning stays in data/.
## A soldier's own hit shapes (HitPart) know their zone and pass it in; the height
## only decides for the plain figures without them (guard.tscn, the range dummy).
## hit_distance is carried for signature parity with WeaponRig.Raycast (the
## sandbox model has no damage falloff); it is not part of DamageInfo.

const ZONES: HitZoneTable = preload("res://data/damage/hit_zones.tres")

## Feet-relative height of the head shapes (guard.tscn Head center 1.62 m,
## radius 0.12 m).
const HEAD_MIN_Y: float = 1.50
## Feet-relative height where the torso shapes start (Torso center 1.19 m,
## size 0.62 m; Legs fill 0–0.88 m).
const TORSO_MIN_Y: float = 0.88


## Builds the DamageInfo for a sandbox-raycast hit on a guard.
## `guard` is the hit CharacterBody3D (the raycast collider, i.e. the Guard).
## hit_distance is carried for signature parity only (see above).
@warning_ignore("unused_parameter")
static func convert(guard: Node3D, damage: float, hit_point: Vector3, hit_distance: float, zone: StringName = &"") -> DamageInfo:
	var info: DamageInfo = DamageInfo.new()
	info.type = &"ballistic"
	info.hit_zone = zone if zone != &"" else zone_at(guard, hit_point)
	info.amount = damage * ZONES.multiplier(info.hit_zone)
	info.hit_position = hit_point
	return info


## Hit zone of a world-space impact point on a guard, by impact height.
static func zone_at(guard: Node3D, hit_point: Vector3) -> StringName:
	var local_y: float = hit_point.y
	if is_instance_valid(guard):
		local_y = (guard.global_transform.affine_inverse() * hit_point).y
	if local_y >= HEAD_MIN_Y:
		return &"head"
	if local_y >= TORSO_MIN_Y:
		return &"torso"
	return &"limb"
