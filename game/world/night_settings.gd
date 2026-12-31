class_name NightSettings
extends Resource
## How a night outside looks. By day the level's own light and sky are used unchanged.

@export_group("Sky and moon")
## How bright the painted sky is by day and by night.
@export var sky_day_exposure: float = 0.62
@export var sky_night_exposure: float = 1.6
## Angle from straight up to the sun at night; more than 90 degrees is below the horizon.
@export_range(90.0, 180.0, 0.1, "radians_as_degrees") var sun_night_angle: float = deg_to_rad(140.0)
@export var moon_size: float = 0.05
@export var cloud_brightness: float = 0.42
## Clouds at night, lit by the moon.
@export var cloud_night: Color = Color(0.3, 0.36, 0.48)
@export var moon_color: Color = Color(0.55, 0.68, 1.0)
@export var moon_energy: float = 0.16
@export var ambient_energy: float = 1.6
## Light from all around: this colour, with this much of the sky's own colour mixed in.
@export var ambient_day: Color = Color(0.62, 0.66, 0.68)
@export var ambient_night: Color = Color(0.11, 0.14, 0.2)
@export_range(0.0, 1.0) var ambient_from_sky: float = 0.35

@export_group("Wind")
@export var wind_speed_m_s: float = 1.0
## Where the wind comes from: 0 = north, 90 = east.
@export_range(-180.0, 180.0, 0.1, "radians_as_degrees") var wind_direction: float = deg_to_rad(-70.0)

@export_group("Far mountains")
## The air in front of them.
@export var haze_day: Color = Color(0.5, 0.58, 0.68)
@export var haze_night: Color = Color(0.06, 0.09, 0.2)
@export_range(0.0, 1.0) var mist_day: float = 0.6
@export_range(0.0, 1.0) var mist_night: float = 0.95

@export_group("Fog")
@export var fog_color: Color = Color(0.045, 0.06, 0.09)
@export var fog_density: float = 0.016
## Fog that lamps shine through (Medium quality and up).
@export var volumetric_density: float = 0.022
## How much of the sky the fog hides (0–1).
@export_range(0.0, 1.0) var fog_over_sky: float = 0.3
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
