class_name ReloadSettings
extends Resource
## What a gun starts with, and the timing of what it does by itself after a shot (data/weapons/reload.tres).

## Full spare magazines, and loose rounds for guns that load round by round.
@export var spare_magazines: int = 3
@export var spare_rounds: int = 60
## Most the player can carry: spare magazines of all kinds together, and loose bullets of each calibre.
@export var magazine_slots: int = 8
@export var bullets_per_caliber: int = 300
## Time to push one bullet into a magazine, or take one out.
@export var bullet_move_s: float = 0.2

## Pause between the last shot of a magazine and the automatic reload.
@export var auto_reload_delay_s: float = 0.35
## Pause between a shot and working the bolt or the pump.
@export var auto_cycle_delay_s: float = 0.15
