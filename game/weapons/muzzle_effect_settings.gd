class_name MuzzleEffectSettings
extends Resource
## Numbers of the flash, smoke and light at the muzzle of a firing gun (see MuzzleEffectRules).
## 1.0 = the size authored in content/effects/muzzle_flash and muzzle_smoke, which suits a rifle.

@export_group("Light")
@export var light_color: Color = Color(1.0, 0.8, 0.5)
@export_range(0.0, 10.0) var light_energy: float = 2.5
@export_range(0.1, 10.0) var light_range_m: float = 2.5
@export_range(0.01, 0.3) var light_time_s: float = 0.05

@export_group("Pistol")
@export_range(0.0, 2.0) var pistol_flash_scale: float = 0.3
@export_range(0.0, 2.0) var pistol_smoke_scale: float = 0.14
@export_range(0.0, 2.0) var pistol_light_scale: float = 0.24

@export_group("Suppressed")
@export_range(0.0, 1.0) var suppressed_flash_scale: float = 0.4
@export_range(0.0, 1.0) var suppressed_light_scale: float = 0.24
