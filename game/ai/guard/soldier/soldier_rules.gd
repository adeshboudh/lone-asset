class_name SoldierRules
extends RefCounted
## Which motion clip a soldier plays, and the maths of the motion added on top of it.

## CALM: on patrol. ALERT: looking for something, rifle ready. FIGHT: rifle at the shoulder.
enum Stance { CALM, ALERT, FIGHT }

const WALK_FROM_M_S: float = 0.2
const RUN_FROM_M_S: float = 3.2


static func stance(state: StringName) -> Stance:
	match state:
		GuardState.COMBAT:
			return Stance.FIGHT
		GuardState.INVESTIGATE, GuardState.SEARCH:
			return Stance.ALERT
	return Stance.CALM


static func clip(how: Stance, speed: float, reloading: bool = false) -> StringName:
	if speed >= RUN_FROM_M_S:
		return &"run"
	var walking: bool = speed >= WALK_FROM_M_S
	if reloading and not walking:
		return &"reload"
	match how:
		Stance.FIGHT:
			return &"aim_walk" if walking else &"aim"
		Stance.ALERT:
			return &"ready_walk" if walking else &"ready"
	return &"walk" if walking else &"idle"


## Plays a walking clip as fast as the guard moves, so the feet do not slide. `clip_speed` 0 = not a walking clip.
static func playback_speed(speed: float, clip_speed: float) -> float:
	return clampf(speed / clip_speed, 0.5, 2.0) if clip_speed > 0.0 else 1.0


## The jolt a hit gives the upper body: an axis times an angle in degrees, tipping it the way the bullet flies.
static func flinch(bullet_direction: Vector3, degrees: float) -> Vector3:
	var flat: Vector3 = Vector3(bullet_direction.x, 0.0, bullet_direction.z)
	return Vector3.UP.cross(flat.normalized()) * degrees if flat.length() > 0.001 else Vector3.ZERO


## A spring without overshoot, exact for any frame time. Returns [offset, velocity] after `delta` seconds.
static func settle(offset: Vector3, velocity: Vector3, rate: float, delta: float) -> Array[Vector3]:
	var pull: Vector3 = velocity + offset * rate
	var fade: float = exp(-rate * delta)
	return [(offset + pull * delta) * fade, (velocity - pull * rate * delta) * fade]


## Speed that makes a resting spring swing out to `peak` before it settles.
static func kick(peak: Vector3, rate: float) -> Vector3:
	return peak * rate * exp(1.0)


## Which way a searching soldier turns the head (degrees): left, right and back, resting at each side.
static func head_sweep(time: float, period_s: float, degrees: float) -> float:
	return clampf(sin(time / maxf(period_s, 0.01) * TAU) * 1.6, -1.0, 1.0) * degrees
