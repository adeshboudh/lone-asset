class_name PaceRules
extends RefCounted
## Pure maths for PaceSettings.

## Speeds (m/s) the head bob, gun bob and footstep rates were made for.
const ANIMATED_WALK: float = 2.5
const ANIMATED_SPRINT: float = 5.0
const ANIMATED_CROUCH: float = 1.0


## How much faster the steps come at another speed. The square root: a faster walker takes longer steps as well.
static func step_rate(speed: float, animated: float) -> float:
	return sqrt(maxf(speed, 0.0) / animated)
