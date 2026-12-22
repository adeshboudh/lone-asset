class_name ViewmodelSlideRules
extends RefCounted
## The slide (or bolt handle) kick of a viewmodel after a shot. Pure data math;
## Weapon keeps the offset and the viewmodel applies it to the slide bone.
## The sandbox numbers are a travel in metres and a recovery rate per second.

## Offset right after a shot: the full travel back.
static func on_shot(travel_m: float) -> float:
	return travel_m


## Recovery toward battery. A locked-open slide (last round fired) stays back.
static func recover(offset_m: float, travel_m: float, rate: float, delta: float, locked_open: bool) -> float:
	if locked_open:
		return travel_m
	var decayed: float = offset_m * exp(-rate * delta)
	if absf(decayed) < 0.0005:
		return 0.0
	return decayed
