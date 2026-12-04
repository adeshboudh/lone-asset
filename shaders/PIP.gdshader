// PICTURE-IN-PICTURE SHADER. Displays the scope camera's image on the lens.
// `viewport` = the SubViewport texture from attachments/acog/ACOG_Active.tscn (a second camera's render).
// unshaded = ignore scene lighting, so the picture looks like a lens image, not a lit surface.
// Optic.gd sets `active` true while aiming through the scope and false otherwise (black lens).
shader_type spatial;
render_mode unshaded;

// Parameters ----------------------------------------

// Variables
uniform sampler2D viewport : source_color, filter_linear;
uniform bool active = true;

// Constants
// Fixed tweaks to make the picture look like glass: slightly dimmer, almost-neutral contrast.
const float brightness = 0.8;
const float contrast = 0.99;

// Fragment ----------------------------------------

// fragment(): per lens pixel: read the camera image at this UV, dim it, apply contrast, output as colour (black if not active).
void fragment()
{
	// Initialize
	vec3 color = texture(viewport, UV).rgb;
	
	// Brightness & contrast
	color *= brightness;
	color = (color - 0.5) * contrast + 0.5;
	
	// Output
	ALBEDO = active ? color : vec3(0.0);
}