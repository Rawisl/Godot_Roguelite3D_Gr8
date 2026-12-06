shader_type spatial;
// One arc round the Gravity Well sphere, drawn on a thin torus: only arc_length of the way round
// is lit, brightest at its head and fading along its tail. SkillAreaFx turns the torus about its
// own axis (the head leads when it turns the positive way) and sets fade.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

// Colours come from the skill palette at run time; these defaults are only for the editor.
uniform vec4 head_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
uniform vec4 tail_color : source_color = vec4(0.54, 0.59, 0.65, 1.0);
// Part of the way round that is lit, and how fast the tail fades (higher is a shorter bright part).
uniform float arc_length = 0.3;
uniform float tail_power = 1.6;
// Soft edge at the head, as a part of the way round.
uniform float head_soft = 0.015;
uniform float arc_alpha = 0.95;
uniform float brightness = 1.6;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: no extra brightness.
uniform float flicker = 1.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float u = fract(-atan(local_pos.z, local_pos.x) / 6.2831853 + 1.0);
	float along = u / max(arc_length, 0.001);
	float lit = step(along, 1.0) * pow(clamp(along, 0.0, 1.0), tail_power);
	lit *= 1.0 - smoothstep(1.0 - head_soft / max(arc_length, 0.001), 1.0, along);
	float facing = abs(dot(NORMAL, VIEW));
	float a = clamp(lit * mix(0.5, 1.0, facing) * arc_alpha * fade, 0.0, 1.0);
	vec3 col = mix(tail_color.rgb, head_color.rgb, clamp(along, 0.0, 1.0)) * mix(1.0, brightness, flicker);
	ALBEDO = col * a;
	ALPHA = a;
}
