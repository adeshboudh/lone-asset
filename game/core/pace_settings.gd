class_name PaceSettings
extends Resource
## How fast the player moves and handles a gun (data/player/pace.tres). The "ease" values are rates (1/s): 95 % of a
## change is done after 3 / ease seconds.

@export_group("Movement")
## Metres per second.
@export var walk_speed: float = 3.2
@export var sprint_speed: float = 6.0
@export var crouch_speed: float = 1.6
@export var walk_ease: float = 6.0
@export var sprint_ease: float = 3.0
## Turning the walking direction on the ground.
@export var direction_ease: float = 8.0
## Standing up and crouching down.
@export var stance_ease: float = 7.0
@export var lean_ease: float = 7.0

@export_group("Gun")
## Seconds until the gun is 95 % of the way to its next pose: aiming, lowering, away from a wall.
@export var pose_time_s: float = 0.28
## Speed of the reload, loading, bolt and ammo check clips; 1 = as animated. Their sounds follow, so they get higher too.
@export var reload_speed: float = 1.2
