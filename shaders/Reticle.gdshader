// RETICLE SHADER. Draws a sight's reticle (red dot / chevron) on a glass lens mesh.
// Used by: attachments/kobra/MT_Kobra_Reticle.tres (scope = false, flat dot glass) and
//          attachments/acog/MT_ACOG_Reticle.tres (scope = true, curved scope lens).
// Idea: the reticle is positioned from the VIEW direction, not from the mesh UV, so it appears to
// float at infinity (collimator look): move your eye slightly and the dot stays on the target.
// WeaponRig.gd ADS() changes `size` and `opacity` at runtime. Sections below: lens shape, edge
// darkening, shadow mask, reticle sampling, reflection, final colour/alpha.
shader_type spatial;
render_mode shadows_disabled;

// Parameters ----------------------------------------

// Variables
// scope: false = flat dot-sight glass, true = scope lens (stronger curve, darker edge)
uniform bool scope = false;
// reticle: the reticle picture (shape in its alpha channel); size: how big it looks; opacity: 0 hidden - 1 shown;
// intensity: brightness multiplier of the red colour
uniform sampler2D reticle : repeat_disable;
uniform float opacity : hint_range(0.0, 1.0, 0.1) = 1.0;
uniform float size : hint_range(0.0, 1.0, 0.01) = 0.1;
uniform float intensity : hint_range(0.0, 10.0, 1.0) = 5.0;

// Globals
global uniform sampler2D Specular : filter_linear_mipmap;

// Varyings
// Varyings: values worked out in vertex() and handed to fragment().
varying float occlusion;
varying float spherical;
varying float shadow;
varying vec3 shadowVertex;
varying vec3 shadowPosition;
varying vec3 reticlePosition;

// Vertex ----------------------------------------

// vertex(): runs per vertex. Works out where the vertex is in view space; used to aim the reticle at the eye.
void vertex()
{
	shadowVertex = ((PROJECTION_MATRIX * MODELVIEW_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	shadowPosition = (INV_PROJECTION_MATRIX * vec4(shadowVertex, 1.0)).xyz;
	reticlePosition = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Fragment ----------------------------------------

// fragment(): runs per pixel of the lens.
void fragment()
{
	// Reticle type ----------------------------------------
	
	if (scope)
	{
		occlusion = 0.5;
		shadow = 0.02;
		spherical = mix(1.0, 2.0, opacity);
	}
	else
	{
		occlusion = 1.0;
		shadow = 1.0;
		spherical = 0.0;
	}
	
	// Fake a curved lens: treat the UV disc as a sphere cap and use its normal for lighting (NORMAL_MAP).
	// Spherical lens ----------------------------------------
	
	vec2 centerUV = UV - vec2(0.5);
	centerUV *= spherical;
	centerUV.y = -centerUV.y;
	float r2 = dot(centerUV, centerUV);
	float z = sqrt(1.0 - r2);
	vec3 normal = normalize(vec3(centerUV.x, centerUV.y, z));
	NORMAL_MAP = normal * 0.5 + 0.5;
	
	// Darken toward the edge of the disc (vignette).
	// Occlusion ----------------------------------------
	
	float edge = smoothstep(occlusion - 0.15, occlusion, length(UV - 0.5));
	edge = 1.0 - edge;
	
	// A mask that hides the reticle when the eye is far off-axis, like a real sight with a limited window.
	// Shadow ----------------------------------------
	
	vec3 shadowOffset = normalize(shadowPosition) + NORMAL;
	float shadowUV = length(shadowOffset.xy / shadow);
	float shadowMask = smoothstep(0.9, 1.0, shadowUV);
	
	// Sample the reticle image using the view direction (not UV): this is what keeps it fixed on the target.
	// Colour is forced red and scaled by intensity.
	// Reticle ----------------------------------------
	
	vec3 reticleOffset = normalize(reticlePosition) + NORMAL;
	vec2 reticleUV = (reticleOffset.xy / size) * vec2(1.0, -1.0);
	vec4 reticleSample = texture(reticle, reticleUV + vec2(0.5, 0.5));
	float reticleAlpha = reticleSample.a * (1.0 - shadowMask);
	vec3 reticleColor = reticleSample.rgb * vec3(intensity, 0.0, 0.0) * reticleAlpha;
	
	// Specular glint on the glass; fades out as the reticle fades in.
	// Reflection ----------------------------------------
	
	float specular = texture(Specular, UV).r;
	float reflection = mix(0.5 * edge, specular * (1.0 - edge), opacity);
	
	// opacity 0 = clear lens; opacity 1 = reticle visible, rest of the lens becomes transparent (alpha blend).
	// Output ----------------------------------------
	
	vec3 color = mix(vec3(0.0), reticleColor, opacity);
	float alpha = mix(1.0, shadowMask + reticleAlpha, opacity * edge);
	
	ALBEDO = color;
	ALPHA = alpha;
	ROUGHNESS = 0.1 + specular;
	SPECULAR = reflection;
	BACKLIGHT = vec3(1.0);
}