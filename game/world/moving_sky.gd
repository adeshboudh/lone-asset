class_name MovingSky
extends Node
## The painted sky: Sky3D's clouds, sun, moon and stars, without Sky3D's own light, fog and clock. The level keeps its
## own lamp for sun and moon; two lamps in here only tell the sky where to paint them.

const SHADER: Shader = preload("res://addons/sky_3d/shaders/SkyMaterial.gdshader")

## Every movement makes the engine redo the light the sky throws, so clouds move in small steps, not in every picture.
const STEP_S: float = 0.1

var _dome: SkyDome
var _since_step: float = 0.0
var _day_angle: float
var _settings: NightSettings


## Gives `environment` the sky. `to_sun` points from the ground to the sun; the moon stands in the same place, because
## the same lamp lights the night.
func setup(environment: Environment, to_sun: Vector3, clouds: float, settings: NightSettings) -> void:
	_settings = settings
	var sky: Sky = Sky.new()
	sky.sky_material = ShaderMaterial.new()
	(sky.sky_material as ShaderMaterial).shader = SHADER
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.sky = sky
	var place: Vector2 = SkyRules.angles(to_sun)
	_day_angle = place.x
	for called: String in ["SunLight", "MoonLight"]:
		var lamp: DirectionalLight3D = DirectionalLight3D.new()
		lamp.name = called
		lamp.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
		add_child(lamp)
	_dome = SkyDome.new()
	_dome.name = "SkyDome"
	_dome.environment = environment
	_dome.fog_enabled = false
	_dome.sun_shadows_enabled = false
	_dome.moon_shadows_enabled = false
	_dome.detailed_reflections = true
	_dome.process_method = SkyDome.MANUAL
	_dome.sun_altitude = place.x
	_dome.sun_azimuth = place.y
	_dome.moon_altitude = place.x
	_dome.moon_azimuth = place.y
	_dome.moon_size = settings.moon_size
	_dome.cumulus_coverage = SkyRules.cloud_cover(clouds)
	_dome.cumulus_enabled = clouds > 0.0
	_dome.cirrus_enabled = clouds > 0.0
	_dome.cumulus_intensity = settings.cloud_brightness
	_dome.clouds_night_color = settings.cloud_night
	_dome.wind_speed = settings.wind_speed_m_s
	_dome.wind_direction = settings.wind_direction
	add_child(_dome)


## `night`: 0 = day, 1 = night.
func show_night(night: float) -> void:
	_dome.sun_altitude = SkyRules.sun_angle(_day_angle, _settings.sun_night_angle, night)
	_dome.exposure = lerpf(_settings.sky_day_exposure, _settings.sky_night_exposure, night)


## A still sky costs less.
func set_moving(moving: bool) -> void:
	set_process(moving)


func _process(delta: float) -> void:
	_since_step += delta
	if _since_step >= STEP_S:
		_dome.process_tick(_since_step)
		_since_step = 0.0
