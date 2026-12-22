// LENS MASK SHADER. A "clear hole": ALPHA 0 so you see the world behind, but depth_draw_always writes depth
// so geometry behind the lens in this mesh cannot draw over it. Used when the scope picture is OFF
// (attachments/common/MT_Mask.tres). The screen texture read is a leftover that has no visible effect at ALPHA 0.
shader_type spatial;
render_mode depth_draw_always, specular_disabled, unshaded;

// Parameters ----------------------------------------

uniform sampler2D screenTexture : hint_screen_texture, filter_linear, repeat_disable;

// Fragment ----------------------------------------

void fragment()
{
	ALBEDO = texture(screenTexture, SCREEN_UV, 0.0).rgb;
	ALPHA = 0.0;
}