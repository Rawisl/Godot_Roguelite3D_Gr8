shader_type spatial;
// Ghost look of a skill: a see-through body in the skill palette's colours with a bright edge where it is
// seen edge-on. Worn by the commander's afterimages as an override. SkillAreaFx sets the colours
// and fade.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_premul_alpha;

// Colours come from the skill palette at run time; these defaults are only for the editor.
uniform vec4 fill_color : source_color = vec4(0.36, 0.4, 0.45, 1.0);
uniform vec4 rim_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
uniform float fill_alpha = 0.35;
// Higher power is a thinner edge.
uniform float rim_power = 2.0;
uniform float rim_alpha = 0.9;
uniform float brightness = 1.3;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: a dimmer edge.
uniform float flicker = 1.0;

void fragment() {
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power) * rim_alpha * mix(0.6, 1.0, flicker);
	vec4 acc = vec4(fill_color.rgb * fill_alpha, fill_alpha);
	acc += vec4(rim_color.rgb * rim, rim);
	acc *= fade;
	ALBEDO = acc.rgb * mix(1.0, brightness, flicker);
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
