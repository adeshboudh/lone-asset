class_name NightMood
extends Node
## Turns day into a foggy, rainy night as the player walks away from the course into the forest.

@export var world: WorldEnvironment
@export var sun: DirectionalLight3D
@export var settings: NightSettings
@export var biome: BiomeSettings
## The ring of far mountains (arena/horizon/); all its parts share one material.
@export var horizon: Node3D
## Half the side of the course; outside of it the dusk begins.
@export var course_half_m: float = 30.5
@export var starts_m: float = 6.0
@export var full_m: float = 30.0

## Lamps in this group throw shadows only at the quality levels that allow it.
const LAMPS: StringName = &"shadow_lamps"

## 0 = day, 1 = night.
var weight: float = 0.0

var _environment: Environment
var _sky: MovingSky
var _mountains: ShaderMaterial
var _day: Dictionary = {}
var _rain: GPUParticles3D
var _quality: int = -1


func _ready() -> void:
	# The level's own environment stays as it is on disk, also for the next time the level is loaded.
	_environment = world.environment.duplicate()
	_sky = MovingSky.new()
	_sky.name = "MovingSky"
	add_child(_sky)
	_sky.setup(_environment, sun.global_basis.z, biome.clouds, settings)
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_environment.ambient_light_sky_contribution = settings.ambient_from_sky
	world.environment = _environment
	# The painted sky has its own lamps.
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_day = {"sun_color": sun.light_color, "sun_energy": sun.light_energy}
	for part: MeshInstance3D in horizon.get_children():
		if _mountains == null:
			_mountains = part.material_override.duplicate()
		part.material_override = _mountains
	_make_rain()


func _process(_delta: float) -> void:
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var at: Vector3 = player.global_position
	var now: float = NightRules.weight(maxf(absf(at.x), absf(at.z)) - course_half_m, starts_m, full_m)
	if now != weight or Settings.quality != _quality:
		weight = now
		_quality = Settings.quality
		_apply()
	if _rain.emitting:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			_rain.global_position = camera.global_position + Vector3.UP * 6.0


func _apply() -> void:
	var values: Dictionary = SettingsRules.preset(Settings.quality)
	var night: bool = weight > 0.0
	_sky.show_night(weight)
	_sky.set_moving(values["moving_sky"])
	var haze: Color = settings.haze_day.lerp(settings.haze_night, weight)
	_mountains.set_shader_parameter(&"haze_color", haze)
	_mountains.set_shader_parameter(&"mist", lerpf(settings.mist_day, settings.mist_night, weight))
	sun.light_color = (_day.sun_color as Color).lerp(settings.moon_color, weight)
	sun.light_energy = lerpf(_day.sun_energy, settings.moon_energy, weight)
	# The moon is too faint for its shadows to be worth their cost on slower computers.
	sun.shadow_enabled = weight < 0.5 or values["moon_shadow"]
	for lamp: Node in get_tree().get_nodes_in_group(LAMPS):
		(lamp as Light3D).shadow_enabled = values["lamp_shadows"]
	_environment.ambient_light_color = settings.ambient_day.lerp(settings.ambient_night, weight)
	_environment.ambient_light_energy = lerpf(1.0, settings.ambient_energy, weight)
	_environment.fog_enabled = night
	_environment.fog_light_color = settings.haze_day.lerp(settings.fog_color, weight)
	_environment.fog_density = settings.fog_density * weight
	_environment.fog_sky_affect = settings.fog_over_sky
	_environment.volumetric_fog_sky_affect = settings.fog_over_sky
	_environment.volumetric_fog_enabled = night and values["volumetric_fog"]
	_environment.volumetric_fog_density = settings.volumetric_density * weight
	_environment.volumetric_fog_albedo = settings.volumetric_albedo
	_environment.volumetric_fog_length = settings.volumetric_length_m
	_environment.tonemap_exposure = lerpf(1.0, settings.exposure, weight)
	_environment.adjustment_enabled = night
	_environment.adjustment_contrast = lerpf(1.0, settings.contrast, weight)
	_environment.adjustment_saturation = lerpf(1.0, settings.saturation, weight)
	var raining: bool = weight >= settings.rain_from
	if raining and not _rain.emitting:
		_rain.amount = NightRules.drops(settings.rain_drops, values["rain"])
	_rain.emitting = raining
	_rain.visible = raining


func _make_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.top_level = true
	_rain.emitting = false
	_rain.visible = false
	_rain.lifetime = 1.1
	_rain.visibility_aabb = AABB(Vector3(-13.0, -16.0, -13.0), Vector3(26.0, 20.0, 26.0))
	_rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fall: ParticleProcessMaterial = ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fall.emission_box_extents = Vector3(11.0, 1.0, 11.0)
	fall.direction = Vector3(0.12, -1.0, 0.05)
	fall.spread = 1.5
	fall.initial_velocity_min = settings.rain_speed_m_s * 0.85
	fall.initial_velocity_max = settings.rain_speed_m_s * 1.15
	fall.gravity = Vector3.ZERO
	# Roofs stop the rain (GPUParticlesCollisionBox3D over them).
	fall.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_rain.process_material = fall
	var drop: QuadMesh = QuadMesh.new()
	drop.size = Vector2(0.007, 0.34)
	# Lit from any side, so the rain shows in the lamps and disappears in the dark.
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.75, 0.82, 0.9, 0.28)
	look.backlight_enabled = true
	look.backlight = Color.WHITE
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# Drops right in front of the eye would look like sticks.
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.8
	look.distance_fade_max_distance = 3.5
	drop.material = look
	_rain.draw_pass_1 = drop
	add_child(_rain)
