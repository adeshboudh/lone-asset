// The needles of small firs: looks like the needles of the large ones (Cosmo Tree Gen's leaves.gdshader, MIT,
// © 2026 CosmonautFrog) and gives way to people.
shader_type spatial;
render_mode cull_disabled;

#include "bend.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;
uniform vec3 backlight : source_color = vec3(0.0);

void vertex() {
	vec3 world = bend((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, MODEL_MATRIX[3].xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 tex_size = vec2(textureSize(albedo_texture, 0));
	vec2 texel = UV * tex_size;
	// Small pictures would lose their holes.
	float mip = 0.5 * log2(max(dot(dFdx(texel), dFdx(texel)), dot(dFdy(texel), dFdy(texel))));
	vec4 picture = textureLod(albedo_texture, UV, clamp(mip, 0.0, log2(min(tex_size.x, tex_size.y)) - 3.0));
	ALBEDO = albedo.rgb * picture.rgb;
	ALPHA = picture.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.5;
	BACKLIGHT = backlight;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
