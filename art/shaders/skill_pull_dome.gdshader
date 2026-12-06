shader_type spatial;
// Half-sphere field of a pulling skill, drawn on a hemisphere mesh standing on the floor:
// - a faint fill and a bright rim where the shell is seen edge-on
// - bands that run up from the floor to the top, so the field reads as drawing in
// SkillAreaFx scales the mesh to grow the field and then shrink it onto the caster, and sets fade.
// Both sides are drawn, depth write is off. Runs on game_time.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

// Colours come from the skill palette at run time; these defaults are only for the editor.
uniform vec4 rim_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
uniform vec4 fill_color : source_color = vec4(0.36, 0.4, 0.45, 1.0);
uniform vec4 band_color : source_color = vec4(0.54, 0.59, 0.65, 1.0);
uniform float fill_alpha = 0.08;
// Rim: higher power is a thinner edge.
uniform float rim_power = 2.5;
uniform float rim_alpha = 0.7;
// Bands from the floor to the top: how many, how wide (part of one band), how fast (bands per second).
uniform float band_count = 6.0;
uniform float band_width = 0.18;
uniform float band_speed = 1.6;
uniform float band_alpha = 0.35;
// Height near the floor over which the shell fades in, as a part of its height.
uniform float floor_soft = 0.06;
uniform float brightness = 1.3;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: a dimmer rim.
uniform float flicker = 1.0;
uniform float game_time = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float rim = pow(1.0 - facing, rim_power) * rim_alpha * mix(0.6, 1.0, flicker);
	// Elevation: 0 at the floor, 1 at the top.
	float h = clamp(local_pos.y / max(length(local_pos), 0.001), 0.0, 1.0);
	float b = fract(h * band_count - game_time * band_speed);
	float band = smoothstep(0.0, band_width * 0.5, b) * (1.0 - smoothstep(band_width * 0.5, band_width, b));
	band *= band_alpha * (1.0 - h * 0.6);
	float floor_k = smoothstep(0.0, floor_soft, h);

	vec4 acc = vec4(fill_color.rgb * fill_alpha, fill_alpha);
	acc += vec4(band_color.rgb * band, band);
	acc += vec4(rim_color.rgb * rim, rim);
	acc *= fade * floor_k;
	ALBEDO = acc.rgb * mix(1.0, brightness, flicker);
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
