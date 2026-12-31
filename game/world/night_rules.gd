class_name NightRules
extends RefCounted
## How far into the night the player is.

## The sky is repainted in this many steps: a new sky colour makes the engine redo its reflections.
const STEPS: int = 24


## 0 = day, 1 = night, growing from `starts_m` to `full_m` outside the course's walls.
static func weight(outside_m: float, starts_m: float, full_m: float) -> float:
	return snappedf(smoothstep(starts_m, full_m, outside_m), 1.0 / STEPS)


## Drops for a quality level; at least one, because an emitter cannot be empty.
static func drops(full: int, share: float) -> int:
	return maxi(1, roundi(full * share))
