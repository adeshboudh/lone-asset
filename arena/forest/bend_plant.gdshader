// Ferns, grass and the bark of small firs: a picture with holes that gives way to people.
shader_type spatial;
render_mode cull_disabled;

#include "bend.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;
uniform vec3 backlight : source_color = vec3(0.0);

void vertex() {
	vec3 world = bend((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, MODEL_MATRIX[3].xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec4 picture = texture(albedo_texture, UV);
	ALBEDO = albedo.rgb * picture.rgb;
	ALPHA = picture.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
	BACKLIGHT = backlight;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
