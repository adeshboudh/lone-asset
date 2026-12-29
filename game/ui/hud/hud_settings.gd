class_name HudSettings
extends Resource
## Tunable numbers of the in-game HUD (data/ui/hud.tres). Pixels are 1080p pixels.

@export_group("Crosshair")
## Smallest space between the centre and each line.
@export var cross_min_gap: float = 5.0
@export var cross_max_gap: float = 110.0
@export var cross_length: float = 10.0
@export var cross_width: float = 2.0
## The cross opens at once and closes this fast (1/s).
@export var cross_close_rate: float = 12.0
## How much of the gun's drift strength the barrel really wanders (19 of 20 times, measured).
@export var cross_drift_reach: float = 0.62

@export_group("Stealth arcs")
## A guard below this suspicion (0-100) shows no arc.
@export var min_suspicion: float = 3.0
@export var arc_radius: float = 170.0
## Half of an arc's length, in degrees.
@export var arc_half_angle_deg: float = 24.0
## An arc is a row of thin lines pointing outward, like a grille. Odd, so that one line points straight at the guard.
@export var tick_count: int = 21
@export var tick_width: float = 2.5
@export var tick_length: float = 14.0
@export var tick_length_spotted: float = 20.0
## Strength of the lines at the two ends of an arc; the middle is 1.
@export_range(0.0, 1.0) var tick_end_alpha: float = 0.15
## Overall strength of the lit and the unlit lines.
@export_range(0.0, 1.0) var tick_alpha: float = 0.85
@export_range(0.0, 1.0) var tick_unlit_alpha: float = 0.25

@export_group("Damage")
## Outside the stealth arcs, so both can be read.
@export var hurt_arc_radius: float = 235.0
@export var hurt_arc_time_s: float = 1.5
@export var hurt_fade_per_s: float = 1.8
@export var hit_marker_time_s: float = 0.15
## Health at or below this is drawn in the danger colour.
@export var low_health: float = 40.0

@export_group("Ammo")
## The reload prompt shows at or below this part of a full magazine.
@export var low_ammo_fraction: float = 0.25
## Gun condition is shown at or below this; jams start below 50.
@export var worn_condition: int = 50

@export_group("Objective marker")
## Added to the target's height.
@export var marker_height_m: float = 1.0
## Space kept free at the screen edges when the target is out of view: sides, top, bottom.
@export var marker_inset_x: float = 120.0
@export var marker_inset_top: float = 210.0
@export var marker_inset_bottom: float = 230.0
@export var marker_aim_alpha: float = 0.35

@export_group("Hint")
## How long the key list stays up at the start of a mission.
@export var hint_time_s: float = 15.0
