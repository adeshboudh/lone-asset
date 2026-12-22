// STANDARD SHADER. GPU code in Godot shading language (GLSL-like), not C++.
// shader_type spatial = a 3D surface shader. Runs on the GPU in 3 stages:
//   vertex()   once per mesh vertex  (below: prepare world position/normal)
//   fragment() once per screen pixel (below: decide color, roughness, normal)
//   light()    once per pixel per light (below: calls custom() in Lighting.gdshaderinc)
// Fed by:      *.tres materials (weapons/ak12/MT_AK-12.tres, character/*.tres) set the
//              `uniform` values; project.godot [shader_globals] sets the `global uniform` ones.
// Game-specific (not generic): weather (rain/snow), world-space noise, metal/occlusion/glow flags.
shader_type spatial;
// Brings in custom(): the light math used by light() at the bottom.
#include "res://shaders/Lighting.gdshaderinc"

// Parameters ----------------------------------------

group_uniforms ____Main____;
// Per-material inputs, set in the .tres via shader_parameter/<name>
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
// limiter: how dark a pixel can be before it loses specular shine (see smoothstep uses below)
uniform float limiter : hint_range(0.0, 1.0, 0.1) = 0.1;

group_uniforms ___Weather____;
// dynamic = wetness follows live rain and the Indoor value (used for held items). Otherwise a per-object mask is used (level pieces).
uniform bool dynamic = false;
uniform bool fractional = false;
uniform bool enableRain = false;
uniform bool enableSnow = false;
uniform float snowTop : hint_range(0.0, 1.0, 0.05) = 0.0;
uniform float snowSide : hint_range(0.0, 1.0, 0.05) = 0.0;
uniform float snowBottom : hint_range(0.0, 1.0, 0.05) = 0.0;

group_uniforms ____Effects____;
uniform bool occlusion = false;
uniform bool noise = false;
uniform bool metal = false;
uniform bool glow = false;

// Globals: one value shared by every shader. Declared in project.godot [shader_globals];
// gameplay code (weather system) changes them at runtime.
global uniform sampler2D Specular : filter_linear_mipmap_anisotropic;
global uniform sampler2D Noise : filter_linear_mipmap;
global uniform sampler2D Ripples : filter_linear_mipmap;
global uniform float Snow;
global uniform float Rain;
global uniform float Indoor;

// Varyings: values computed in vertex() and handed to fragment().
varying vec3 worldNormal;
varying vec3 worldPosition;
varying float bottomMask;
varying float objectY;

// Vertex ----------------------------------------

// vertex(): per vertex. Saves world-space normal/position and a height mask for the fragment stage.
void vertex()
{
	worldNormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	worldPosition = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bottomMask = smoothstep(1.0, 0.0, VERTEX.y);
	objectY = MODEL_MATRIX[3].y;
}

// Fragment ----------------------------------------

// fragment(): per pixel. Builds the colour in layers: base texture > metal tint > snow > rain > noise > occlusion > glow.
// Each layer is switched by a uniform flag set in the material (.tres).
void fragment()
{
	// Initialize ----------------------------------------
	
	vec3 color = texture(albedo, UV).rgb * tint.rgb;
	vec3 detail = texture(normal, UV).rgb;  // the _NR texture, used as a normal map at the end (NORMAL_MAP)
	float specular = texture(Specular, UV * 2.0).r;  // global specular texture: shininess pattern
	float roughness = 0.5;  // fixed base roughness; NOT read from a texture. Rain lowers it below.

	// metal: multiply colour by a Fresnel-weighted shiny value so metal edges catch light.
	// Metal ----------------------------------------
	
	if (metal)
	{
		float metalness = pow(clamp(1.0 - dot(NORMAL, VIEW), 0.5, 1.0), 1.0);
		color *= mix(color, vec3(specular * 10.0), metalness);
	}
	
	// enableSnow: add white to surfaces facing up (top), sideways (side) and down (bottom) by the snow amounts times global Snow.
	// Snow ----------------------------------------
	
	if (enableSnow)
	{
		// Snow mask
		float snowMask = 1.0;
		
		// Fractional
		if (fractional)
		{
			float YFraction = abs(fract(objectY / 0.1) * 0.1);
			float epsilon = 0.0001;
			snowMask = float(min(YFraction, 0.1 - YFraction) > (0.005 + epsilon));
		}
		
		// Snow output
		float topCoverage = worldNormal.y + color.r - (1.0 - snowTop);
		float topOutput = smoothstep(0.8, 1.0, topCoverage + color.r);
		float sideCoverage = 1.0 + color.r - (1.0 - snowSide);
		float sideOutput = smoothstep(0.8, 1.0, sideCoverage + color.r);
		float bottomCoverage = 1.0 + color.r - (1.0 - snowBottom);
		float bottomOutput = smoothstep(0.8, 1.0, bottomCoverage * bottomMask + color.r);
		float snowOutput = topOutput + sideOutput + bottomOutput;
		color += vec3(0.2, 0.2, 0.2) * snowOutput * Snow * snowMask;
	}
	
	// enableRain: animated ripple pattern lowers roughness (wet look) in proportion to global Rain.
	// dynamic = follow Rain and Indoor live; otherwise use the per-object rainMask.
	// Rain ----------------------------------------
	
	if (enableRain)
	{
		// Rain mask
		float rainMask = 1.0;
		
		// Fractional
		if (fractional)
		{
			float YFraction = abs(fract(objectY / 0.2) * 0.2);
			float epsilon = 0.0001;
			rainMask = float(min(YFraction, 0.2 - YFraction) > (0.005 + epsilon));
		}
		
		// Rain output
		float ripples = texture(Ripples, UV * 8.0).r;
		float rippleUV = texture(Noise, UV * 8.0 + TIME / 10.0).r;
		float rippleMask = smoothstep(0.5, 1.0, rippleUV * smoothstep(0.0, 0.5, worldNormal.y));
		float rainOutput = ripples * rippleMask * 1000.0;
		
		// Rain type
		if(dynamic) { roughness = mix(roughness, (roughness / 2.0) - rainOutput, Rain * (1.0 - Indoor)); }
		else { roughness = mix(roughness, (roughness / 1.5) - rainOutput, Rain * rainMask); }
	}

	// noise: project a noise/specular texture in world space on walls and floors to hide texture tiling.
	// Noise ----------------------------------------

	if (noise)
	{
		// Projection
		vec2 projection;
		if (abs(worldNormal).y > abs(worldNormal).x && abs(worldNormal).y > abs(worldNormal).z) { projection = worldPosition.xz; }
		else if (abs(worldNormal).x > abs(worldNormal).y && abs(worldNormal).x > abs(worldNormal).z) { projection = -worldPosition.zy; }
		else { projection = -worldPosition.xy; }
		
		// Planar mask
		vec3 absNormal = abs(worldNormal);
		float maxNormal = max(max(absNormal.x, absNormal.y), absNormal.z);
		float secondMax = max(min(absNormal.x, absNormal.y), min(max(absNormal.x, absNormal.y), absNormal.z));
		float transitionFactor = smoothstep(0.0, 1.0, maxNormal - secondMax);
		float planarMask = transitionFactor;
		
		// Noise projection
		float noiseLayer = texture(Noise, projection * vec2(0.1, 0.05)).r;
		color *= mix(1.0, noiseLayer, 0.4 * planarMask);
		
		// Specular mask
		float specularMask = planarMask;
		specularMask *= mix(1.0, 0.5, (1.0 - COLOR.r));
		
		// Specular projection
		float specularProjection = texture(Specular, projection * 0.2).r * specularMask;
		SPECULAR = specularProjection * smoothstep(0.0, limiter, color.r);
	}
	else
	{
		SPECULAR = specular * smoothstep(0.0, limiter, color.r);
	}
	
	// occlusion: darken parts of the mesh using the vertex colour red channel (baked ambient occlusion).
	// Occlusion ----------------------------------------
	
	if (occlusion)
	{
		color *= mix(1.0, 0.6, (1.0 - COLOR.r));
	}
	
	// glow: brighten parts marked in vertex colour (emissive look).
	// Glow ----------------------------------------
	
	if (glow)
	{
		color += color * (1.0 - COLOR.r) * 100.0;
	}
	
	// Output ----------------------------------------
	// Engine built-ins: ALBEDO = base color, ROUGHNESS, NORMAL_MAP = bump data.
	
	ALBEDO = color;
	ROUGHNESS = roughness;
	NORMAL_MAP = detail;
}

// Light ----------------------------------------

// light(): per pixel per light. Hands off to custom() in Lighting.gdshaderinc for the diffuse/specular maths.
void light()
{
	vec3 color = texture(albedo, UV).rgb * tint.rgb;
	float specular = texture(Specular, UV).r;
	custom(color, tint, limiter, specular, metal, ROUGHNESS, METALLIC, NORMAL, LIGHT, VIEW, ALBEDO, ATTENUATION, LIGHT_COLOR, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
