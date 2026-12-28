shader_type spatial;
// Rained-on concrete: dark, with puddles in the low spots that mirror the lamps and ripple.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D puddle_noise : filter_linear_mipmap, repeat_enable;
uniform float tile_m = 4.0;
uniform float puddle_m = 11.0;
uniform vec3 tint : source_color = vec3(0.6, 0.62, 0.66);
uniform float puddle_from = 0.5;
uniform float puddle_to = 0.62;

varying vec3 world_at;
varying vec3 world_up;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// One ring per cell, starting at its own moment.
vec2 ripple(vec2 at, float time) {
	vec2 cell = floor(at);
	vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
	float age = fract(time + h.x);
	vec2 off = fract(at) - 0.3 - 0.4 * h;
	float d = length(off);
	float ring = sin((d - age * 0.45) * 60.0) * smoothstep(0.06, 0.0, abs(d - age * 0.45)) * (1.0 - age);
	return off / max(d, 0.001) * ring;
}

void fragment() {
	vec2 uv = world_at.xz / tile_m;
	if (abs(world_up.y) < 0.5) {
		uv = vec2(world_at.x + world_at.z, world_at.y) / tile_m;
	}
	float flat_part = smoothstep(0.8, 0.98, world_up.y);
	float pool = smoothstep(puddle_from, puddle_to, texture(puddle_noise, world_at.xz / puddle_m).r) * flat_part;
	vec3 wet = texture(albedo_texture, uv).rgb * tint;
	ALBEDO = mix(wet, wet * 0.35, pool);
	ROUGHNESS = mix(texture(rough_texture, uv).r * 0.55, 0.03, pool);
	SPECULAR = 0.5;
	vec2 rings = (ripple(world_at.xz * 2.2, TIME * 1.1) + ripple(world_at.xz * 3.1 + 7.0, TIME * 0.9)) * pool;
	vec3 bumps = texture(normal_texture, uv).rgb;
	NORMAL_MAP = mix(bumps, vec3(0.5, 0.5, 1.0), pool) + vec3(rings * 0.12, 0.0);
	NORMAL_MAP_DEPTH = 0.9;
}
