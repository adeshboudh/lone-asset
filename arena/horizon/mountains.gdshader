shader_type spatial;
// Far mountains: the colours of the mesh, fading into the air with distance and near the ground.
// They take no part in the level's fog, which would hide them completely.
render_mode fog_disabled, specular_disabled;

uniform vec3 haze_color : source_color = vec3(0.6, 0.68, 0.78);
// Distance at which about two thirds of a mountain's foot have faded.
uniform float haze_distance = 2400.0;
// Peaks stand out of the mist that lies below this height.
uniform float mist_height = 120.0;
uniform float mist : hint_range(0.0, 1.0) = 0.35;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float haze = 1.0 - exp(-distance(at, CAMERA_POSITION_WORLD) / haze_distance);
	haze = max(haze, mist * (1.0 - smoothstep(0.0, mist_height, at.y)));
	ALBEDO = COLOR.rgb * (1.0 - haze);
	EMISSION = haze_color * haze;
	ROUGHNESS = 1.0;
}
