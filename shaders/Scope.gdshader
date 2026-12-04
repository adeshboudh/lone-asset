// Scope.gdshader for the sandbox, copied from rtv_full/Shaders/Scope.gdshader.
// SANDBOX EDIT: include path rewritten to res://shaders/.
shader_type spatial;
render_mode depth_draw_always;
#include "res://shaders/Lighting.gdshaderinc"

// Parameters ----------------------------------------

group_uniforms ____Main____;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float limiter : hint_range(0.0, 1.0, 0.1) = 0.1;

group_uniforms ____Occlusion____;
uniform sampler2D occlusion : source_color, filter_linear_mipmap;
uniform float occlusionAmount : hint_range(0.0, 1.0, 0.1) = 1.0;

// Globals
global uniform sampler2D Specular : filter_linear_mipmap_anisotropic;
global uniform sampler2D Noise : filter_linear_mipmap;
global uniform sampler2D Ripples : filter_linear_mipmap;
global uniform float Rain;
global uniform float Indoor;
global uniform bool Occlusion;

// Varyings
varying vec3 worldNormal;

// Vertex ----------------------------------------

void vertex()
{
	worldNormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Fragment ----------------------------------------

void fragment()
{
	// Initialize ----------------------------------------
	
	vec3 color = texture(albedo, UV).rgb * tint.rgb;
	vec3 detail = texture(normal, UV).rgb;
	vec3 darkening = texture(occlusion, UV).rgb;
	float specular = texture(Specular, UV * 2.0).r;
	float roughness = 0.5;
	
	// Metal ----------------------------------------
	
	float fresnel = pow(clamp(1.0 - dot(NORMAL, VIEW), 0.5, 1.0), 1.0);
	color *= mix(color, vec3(specular * 10.0), fresnel);
	
	// Rain ----------------------------------------
	
	float ripples = texture(Ripples, UV * 8.0).r;
	float rippleUV = texture(Noise, UV * 8.0 + TIME / 10.0).r;
	float rippleMask = smoothstep(0.5, 1.0, rippleUV * smoothstep(0.0, 0.5, worldNormal.y));
	float rainOutput = ripples * rippleMask * 1000.0;
	roughness = mix(roughness, (roughness / 2.0) - rainOutput, Rain * (1.0 - Indoor));
	
	// Output ----------------------------------------
	
	ALBEDO = Occlusion ? mix(color, color * darkening, occlusionAmount) : color;
	SPECULAR = specular * smoothstep(0.0, limiter, color.r);
	ROUGHNESS = roughness;
	NORMAL_MAP = detail;
	ALPHA = 1.0;
}

// Light ----------------------------------------

void light()
{
	vec3 color = texture(albedo, UV).rgb * tint.rgb;
	float specular = texture(Specular, UV).r;
	custom(color, tint, limiter, specular, true, ROUGHNESS, METALLIC, NORMAL, LIGHT, VIEW, ALBEDO, ATTENUATION, LIGHT_COLOR, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
