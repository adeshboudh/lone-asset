class_name SettingsRules
extends RefCounted
## Pure rules for the player settings (design §15).

## Mouse sensitivity 1.0 is the standard: 0.022 degrees per mouse count, the usual shooter baseline.
## One full turn is 360 / (0.022 * sensitivity) counts: 17 cm of mouse travel at 2400 DPI, 52 cm at 800 DPI.
const SENSITIVITY_STANDARD: float = 1.0
const DEGREES_PER_COUNT: float = 0.022
const SENSITIVITY_MIN: float = 0.01
const SENSITIVITY_MAX: float = 20.0
const RENDER_SCALE_MIN: float = 0.5
const RENDER_SCALE_MAX: float = 1.0

enum Quality { LOW, MEDIUM, HIGH, ULTRA }

## What each quality preset turns on (design §9). Render scale is a separate setting.
const PRESETS: Dictionary = {
	Quality.LOW: {"shadow_size": 1024, "soft_shadows": 0, "msaa": 0, "fxaa": true, "ssao": false, "glow": false,
		"lamp_shadows": false, "moon_shadow": false, "volumetric_fog": false, "ssr": false, "ssil": false, "sdfgi": false, "rain": 0.4,
		"tree_detail": 0.4, "moving_sky": false},
	Quality.MEDIUM: {"shadow_size": 2048, "soft_shadows": 1, "msaa": 0, "fxaa": true, "ssao": false, "glow": true,
		"lamp_shadows": true, "moon_shadow": false, "volumetric_fog": true, "ssr": false, "ssil": false, "sdfgi": false, "rain": 0.7,
		"tree_detail": 1.0, "moving_sky": true},
	Quality.HIGH: {"shadow_size": 4096, "soft_shadows": 2, "msaa": 2, "fxaa": false, "ssao": true, "glow": true,
		"lamp_shadows": true, "moon_shadow": true, "volumetric_fog": true, "ssr": true, "ssil": false, "sdfgi": false, "rain": 1.0,
		"tree_detail": 1.0, "moving_sky": true},
	Quality.ULTRA: {"shadow_size": 8192, "soft_shadows": 3, "msaa": 2, "fxaa": false, "ssao": true, "glow": true,
		"lamp_shadows": true, "moon_shadow": true, "volumetric_fog": true, "ssr": true, "ssil": true, "sdfgi": true, "rain": 1.0,
		"tree_detail": 1.4, "moving_sky": true},
}

## Volume sliders run 0–1; below this a bus is muted.
const SILENT_BELOW: float = 0.001


static func clamp_sensitivity(value: float) -> float:
	return clampf(value, SENSITIVITY_MIN, SENSITIVITY_MAX)


## The sensitivity typed by the player, clamped; `fallback` when the text is not a number. Accepts a decimal comma.
static func parse_sensitivity(text: String, fallback: float) -> float:
	var number: String = text.strip_edges().replace(",", ".")
	return clamp_sensitivity(number.to_float()) if number.is_valid_float() else fallback


## Degrees the view turns for a mouse movement in raw counts (InputEventMouseMotion.screen_relative).
static func look_degrees(counts: Vector2, sensitivity: float) -> Vector2:
	return counts * DEGREES_PER_COUNT * sensitivity


static func volume_db(linear: float) -> float:
	if linear < SILENT_BELOW:
		return -80.0
	return linear_to_db(clampf(linear, 0.0, 1.0))


## Vertical look delta after the invert option.
static func look_y(delta_y: float, invert: bool) -> float:
	return -delta_y if invert else delta_y


static func clamp_render_scale(value: float) -> float:
	return clampf(value, RENDER_SCALE_MIN, RENDER_SCALE_MAX)


static func preset(quality: int) -> Dictionary:
	return PRESETS[clampi(quality, Quality.LOW, Quality.ULTRA)]
