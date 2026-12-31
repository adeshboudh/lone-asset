class_name SoldierMotionSettings
extends Resource
## How much a soldier moves on top of the motion clips. Looks only: aim, senses and hit shapes do not change.

@export_group("Hit reaction (degrees the upper body is thrown)")
@export var hit_head_deg: float = 26.0
@export var hit_torso_deg: float = 18.0
@export var hit_limb_deg: float = 11.0
## Several quick hits never throw it further than this.
@export var hit_max_deg: float = 32.0
## Higher = the body recovers faster (it is thrown furthest after 1 / this many seconds).
@export var hit_recovery_rate: float = 11.0

@export_group("Searching")
## How far the head turns to each side. The guard's sight does not turn with it, so keep it well inside the field of view.
@export var look_deg: float = 28.0
@export var look_period_s: float = 3.4
## Forward lean of the upper body.
@export var lean_deg: float = 7.0
## Seconds to take up or leave the searching posture.
@export var posture_blend_s: float = 0.4
