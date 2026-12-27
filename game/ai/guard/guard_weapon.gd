class_name GuardWeapon
extends Node
## A guard's rifle (design §7.1). Hitscan like the player's sandbox raycast:
## one physics ray per shot from the muzzle toward the target, stopped by
## cover, hurting whatever HealthComponent it touches.
## Task 4: the retired BallisticsSystem/WeaponLogic path is cut (both retired
## with the old weapon framework). Rate limiting, stats, noise and sound all
## still come from the guard's profile weapon; guards keep infinite reserve
## (the old logic reloaded a fresh magazine) until guard magazines return.

## Physics layers 1 (world) + 2 (characters): cover stops bullets, the player
## and other guards can be hit. Same mask the retired ballistics used.
const HIT_MASK: int = 3

signal fired(origin: Vector3, direction: Vector3)

## Rounds fired since the scene started (debug text; replaces the retired logic.magazine count).
var shots_fired: int = 0

var _guard: Guard
var _cooldown: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_guard = get_parent() as Guard
	_rng.randomize()


## Where bullets leave the weapon.
func muzzle_position() -> Vector3:
	return _guard.eye_position() + _guard.facing() * 0.5 + Vector3.DOWN * 0.25


## Time passing with the trigger held or not. Returns how many rounds were fired this tick.
## `error_deg` is the aim error (cone half-angle) around the direction to `target_point`.
func update(delta: float, trigger_down: bool, target_point: Vector3, error_deg: float) -> int:
	_cooldown = maxf(0.0, _cooldown - delta)
	if not trigger_down or _cooldown > 0.0:
		return 0
	var weapon: WeaponDefinition = _guard.profile.weapon
	_cooldown = 60.0 / maxf(weapon.fire_rate_rpm, 1.0)
	var origin: Vector3 = muzzle_position()
	var to_target: Vector3 = target_point - origin
	if to_target.length() < 0.001:
		return 0
	var direction: Vector3 = _spread(to_target.normalized(), error_deg)
	_fire(origin, direction, weapon)
	return 1


func _fire(origin: Vector3, direction: Vector3, weapon: WeaponDefinition) -> void:
	shots_fired += 1
	var space: PhysicsDirectSpaceState3D = _guard.get_world_3d().direct_space_state
	var exclude: Array[RID] = [_guard.get_rid()]
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + direction * weapon.max_range, HIT_MASK, exclude)
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		_guard.get_tree().call_group(ImpactEffects.GROUP, &"show_hit", collider, hit["position"], hit["normal"], _guard)
		var component: HealthComponent = HealthComponent.of(collider)
		if component != null:
			var info: DamageInfo = DamageInfo.new()
			info.type = &"ballistic"
			info.amount = weapon.damage
			info.source = _guard
			info.hit_position = hit["position"]
			info.hit_normal = hit["normal"]
			info.direction = direction
			component.apply_damage(info)
	NoiseSystem.emit_noise(NoiseEvent.SHOT_SUPPRESSED if weapon.suppressed else NoiseEvent.SHOT, origin, weapon.noise_radius_m, _guard)
	Audio.play_3d(weapon.fire_sound, origin, &"Weapons", 0.0, _guard)
	fired.emit(origin, direction)


## Random direction inside a cone of half-angle `error_deg` around `aim`.
func _spread(aim: Vector3, error_deg: float) -> Vector3:
	if error_deg <= 0.0:
		return aim
	var up: Vector3 = Vector3.UP if absf(aim.y) < 0.99 else Vector3.RIGHT
	var tangent: Vector3 = aim.cross(up).normalized()
	var bitangent: Vector3 = aim.cross(tangent).normalized()
	var radius: float = tan(deg_to_rad(error_deg)) * sqrt(_rng.randf())
	var angle: float = _rng.randf() * TAU
	return (aim + (tangent * cos(angle) + bitangent * sin(angle)) * radius).normalized()
