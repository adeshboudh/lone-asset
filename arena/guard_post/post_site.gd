class_name PostSite
extends RefCounted
## Where the guard post stands in the forest. The forest builder levels the ground here and keeps trees and rocks away.

const CENTER_X: float = -80.0
## Half the side of the level ground.
const HALF: float = 15.0
## The level ground meets the hills over this distance.
const BLEND: float = 9.0


## 1 on the level ground, 0 on the untouched hills. `center_z` is where the path crosses CENTER_X.
static func level_weight(x: float, z: float, center_z: float) -> float:
	var outside: float = maxf(absf(x - CENTER_X), absf(z - center_z)) - HALF
	return 1.0 - smoothstep(0.0, BLEND, outside)
