class_name BulletRules
extends RefCounted
## Pure rules for a bullet in flight: gravity, air drag, sight setting and passing by. What it does when it hits
## something is in ImpactRules.

const SPEED_OF_SOUND: float = 340.0


## Velocity after `delta` seconds of gravity and air drag.
static func fly(velocity: Vector3, gravity: float, drag_per_m: float, delta: float) -> Vector3:
	var speed: float = velocity.length()
	return velocity / (1.0 + drag_per_m * speed * delta) + Vector3.DOWN * gravity * delta


## How far a bullet fired level has fallen after `distance` metres, slowing down on the way.
static func drop(distance: float, speed: float, gravity: float, drag_per_m: float) -> float:
	var twice: float = 2.0 * drag_per_m
	if twice * distance < 0.001:
		return 0.5 * gravity * pow(distance / speed, 2.0)
	return gravity / (twice * speed * speed) * ((exp(twice * distance) - 1.0) / twice - distance)


## The direction to fire in, so that the bullet meets the line of `aim` again after `zero_m` metres.
static func zeroed(aim: Vector3, zero_m: float, speed: float, gravity: float, drag_per_m: float) -> Vector3:
	if zero_m <= 0.0:
		return aim.normalized()
	return (aim.normalized() * zero_m + Vector3.UP * drop(zero_m, speed, gravity, drag_per_m)).normalized()


## The nearest point to `listener` when the bullet flew past it between `from` and `to`, closer than `reach`.
## Vector3.INF when it did not: a bullet still on its way, or one that stopped short, has not passed.
static func passed_at(from: Vector3, to: Vector3, listener: Vector3, reach: float) -> Vector3:
	var path: Vector3 = to - from
	var share: float = (listener - from).dot(path) / maxf(path.length_squared(), 0.0001)
	if share <= 0.0 or share >= 1.0:
		return Vector3.INF
	var nearest: Vector3 = from + path * share
	return nearest if nearest.distance_to(listener) <= reach else Vector3.INF
