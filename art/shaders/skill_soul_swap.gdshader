shader_type spatial;
// The soul a Soul Swap leaves behind and the dim shape of the commander it leaves at the place it jumps from: a
// see-through fox, pale blue at the head and violet at the feet, with a bright white edge where it is seen edge-on,
// slow bands of light rising through it and a body that melts into the rune ring at the foot (`foot_y` is the ground
// height under it). `fade` dims the whole copy (the dim shape runs it down), `flicker` 0 (Reduce flashing) stills
// the bands and lowers the edge. It is a different look from the cracked glass of After Image and from the solid
// Mirror Fox decoy: soft, floating and bright at the rim.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 pale_color : source_color = vec4(0.72, 0.86, 1.0, 1.0);
uniform vec4 violet_color : source_color = vec4(0.5, 0.36, 0.9, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.28;
// Higher power is a thinner edge.
uniform float rim_power = 2.0;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.95;
// Metres between two bands, how fast they rise (metres a second) and how bright they are.
uniform float band_gap = 0.45;
uniform float band_speed = 0.5;
uniform float band_gain = 0.35;
// Metres over which the body melts into the ground at its foot.
uniform float melt_m = 0.5;
uniform float foot_y = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power) * rim_alpha * mix(0.6, 1.0, flicker);
	float height = v_world.y - foot_y;
	float up = clamp(height / 1.6, 0.0, 1.0);
	float melt = smoothstep(0.0, melt_m, height);
	float phase = height / band_gap - game_time * band_speed / band_gap * flicker;
	float band = smoothstep(0.55, 1.0, 0.5 + 0.5 * sin(phase * 6.2831853)) * band_gain;
	vec3 body = mix(violet_color.rgb, pale_color.rgb, up);
	vec3 col = body * (fill_alpha + band) + mix(pale_color.rgb, core_color.rgb, 0.6) * rim;
	float alpha = fill_alpha + band + rim;
	vec4 acc = vec4(col, alpha) * melt * fade;
	ALBEDO = acc.rgb;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
