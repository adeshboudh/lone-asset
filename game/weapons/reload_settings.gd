class_name ReloadSettings
extends Resource
## What a gun starts with, and the timing of what it does by itself after a shot (data/weapons/reload.tres).

## Full spare magazines, and loose rounds for guns that load round by round.
@export var spare_magazines: int = 3
@export var spare_rounds: int = 60

## Pause between the last shot of a magazine and the automatic reload.
@export var auto_reload_delay_s: float = 0.35
## Pause between a shot and working the bolt or the pump.
@export var auto_cycle_delay_s: float = 0.15
