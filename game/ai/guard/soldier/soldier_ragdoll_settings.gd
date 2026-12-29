class_name SoldierRagdollSettings
extends Resource
## How a killed soldier falls. Pushes are stronger than a real bullet's so that they can be seen.

@export_group("Push of the bullet (N s)")
@export var head_push: float = 9.0
@export var torso_push: float = 60.0
@export var limb_push: float = 22.0

@export_group("Knees giving way (rad/s)")
## Shot in the head: every muscle lets go at once and the body drops where it stands.
@export var head_buckle: float = 5.0
@export var torso_buckle: float = 2.5
@export var limb_buckle: float = 3.5
## For how long.
@export var buckle_s: float = 0.4
## Once a knee is bent this far, weight does the rest.
@export var buckle_to_deg: float = 65.0

@export_group("Body")
## Damping of the joints at the moment of death and once limp. High = stiff.
@export var stiff_damp: float = 2.5
@export var limp_damp: float = 0.9
@export var limp_after_s: float = 0.6
## Resistance of the spine, neck, hips and shoulders to turning (1/s) at the moment of death and once limp.
@export var muscle_start: float = 14.0
@export var muscle_limp: float = 5.0
@export var friction: float = 0.9
## No part ever moves (m/s) or turns (rad/s) faster than this.
@export var top_speed: float = 9.0
@export var top_turn: float = 14.0
## Random sideways turn, so that no two falls are the same (rad/s).
@export var random_turn: float = 1.2

@export_group("Coming to rest")
## Once slower than this (m/s, average of all parts), the body is damped this much.
@export var calm_speed: float = 0.35
@export var calm_damp: float = 8.0
## Slower than this (m/s, average of all parts) for rest_s, or older than longest_s: the body stops being simulated and stays as it lies.
@export var rest_speed: float = 0.08
@export var rest_s: float = 0.5
@export var longest_s: float = 8.0
