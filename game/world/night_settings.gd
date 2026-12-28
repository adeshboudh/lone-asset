class_name NightSettings
extends Resource
## How a night outside looks. By day the level's own light and sky are used unchanged.

@export_group("Sky and moon")
@export var sky_top: Color = Color(0.008, 0.012, 0.024)
@export var sky_horizon: Color = Color(0.03, 0.042, 0.065)
@export var moon_color: Color = Color(0.55, 0.68, 1.0)
@export var moon_energy: float = 0.16
@export var ambient_energy: float = 1.6

@export_group("Fog")
@export var fog_color: Color = Color(0.045, 0.06, 0.09)
@export var fog_density: float = 0.016
## Fog that lamps shine through (Medium quality and up).
@export var volumetric_density: float = 0.022
@export var volumetric_albedo: Color = Color(0.75, 0.82, 0.95)
@export var volumetric_length_m: float = 70.0

@export_group("Picture")
@export var exposure: float = 1.25
@export var contrast: float = 1.08
@export var saturation: float = 0.86

@export_group("Rain")
@export var rain_drops: int = 1500
@export var rain_speed_m_s: float = 11.0
## Rain falls once the night is this far along (0–1).
@export_range(0.0, 1.0) var rain_from: float = 0.35
