class_name SkyRules
extends RefCounted
## Where sun and moon stand in the painted sky, and how cloudy it is.


## Angle from straight up and compass angle (radians) of a direction that points to the sun, as Sky3D counts them.
static func angles(to_sun: Vector3) -> Vector2:
	var at: Vector3 = to_sun.normalized()
	return Vector2(acos(clampf(at.y, -1.0, 1.0)), atan2(at.x, at.z))


## The sun sinks from where it stands by day to `night_angle` as the night (0–1) comes.
static func sun_angle(day_angle: float, night_angle: float, night: float) -> float:
	return lerpf(day_angle, night_angle, clampf(night, 0.0, 1.0))


## Part of the sky with clouds for a biome's cloud strength (0–5): from clear to overcast.
static func cloud_cover(strength: float) -> float:
	return 0.0 if strength <= 0.0 else lerpf(0.4, 0.9, clampf(strength / 5.0, 0.0, 1.0))
