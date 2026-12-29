shader_type spatial;
// Body of the Gravity Well sphere: flat black with a thin glow on its outline in the palette's
// colour, like the edge of a black hole. SkillAreaFx scales the sphere and sets fade.
// It covers what is behind it, so rubble inside the sphere stays hidden.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_always, blend_premul_alpha;

uniform vec4 body_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// The outline colour comes from the skill palette at run time; this default is only for the editor.
uniform vec4 rim_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
// Higher power is a thinner outline.
uniform float rim_power = 4.0;
uniform float rim_strength = 1.2;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: a dimmer outline.
uniform float flicker = 1.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = clamp(pow(1.0 - facing, rim_power) * rim_strength * mix(0.6, 1.0, flicker), 0.0, 1.0);
	ALBEDO = mix(body_color.rgb, rim_color.rgb, rim) * fade;
	ALPHA = fade;
}
