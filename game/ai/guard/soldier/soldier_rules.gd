class_name SoldierRules
extends RefCounted
## Which motion clip a soldier plays.

const WALK_FROM_M_S: float = 0.2
const RUN_FROM_M_S: float = 3.2


static func clip(dead: bool, fighting: bool, speed: float) -> StringName:
	if dead:
		return &"death"
	if speed >= RUN_FROM_M_S:
		return &"run"
	if speed >= WALK_FROM_M_S:
		return &"aim_walk" if fighting else &"walk"
	return &"aim" if fighting else &"idle"


## Plays a walking clip as fast as the guard moves, so the feet do not slide. `clip_speed` 0 = not a walking clip.
static func playback_speed(speed: float, clip_speed: float) -> float:
	return clampf(speed / clip_speed, 0.5, 2.0) if clip_speed > 0.0 else 1.0
