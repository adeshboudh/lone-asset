// Objective.gdshader for the sandbox, copied from rtv_full/Shaders/Objective.gdshader.
// SANDBOX EDIT: include path rewritten to res://shaders/.
shader_type spatial;
render_mode shadows_disabled;

// Parameters ----------------------------------------

// Constants
const float occlusion = 0.5;
const float spherical = 1.0;

// Globals
global uniform sampler2D Specular : filter_linear_mipmap;

// Fragment ----------------------------------------

void fragment()
{
	// Spherical lens
	vec2 centerUV = UV - vec2(0.5);
	centerUV *= spherical;
	centerUV.y = -centerUV.y;
	float r2 = dot(centerUV, centerUV);
	float z = sqrt(1.0 - r2);
	vec3 normal = normalize(vec3(centerUV.x, centerUV.y, z));
	NORMAL_MAP = normal * 0.5 + 0.5;
	
	// Occlusion
	float edge = smoothstep(occlusion - 0.15, occlusion, length(UV - 0.5));
	edge = 1.0 - edge;
	
	// Specular
	float specular = texture(Specular, UV).r;
	
	// Output
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.1 + specular;
	SPECULAR = 0.4 * edge;
}