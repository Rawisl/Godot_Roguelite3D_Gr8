shader_type spatial;
// The circle that opens under the commander as Star Shower is called: rings of runes turning against each other,
// a light running round the outer ring and small stars like marks on a star map. It is only the start of the cast,
// not an area that hurts. `open` (0 to 1) draws it in, `out_share` (0 to 1) puts its stars out one by one and
// fades it; game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 light_color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.42, 0.3, 0.95, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform float out_share : hint_range(0.0, 1.0) = 0.0;
uniform float game_time = 0.0;

float line_at(float r, float at, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(r - at));
}

float runes(float a, float r, float at, float count) {
	float cell = fract(a / TAU * count);
	float id = floor(a / TAU * count);
	float v = (r - at) / 0.07;
	float stem = step(abs(cell - 0.45), 0.07) * step(abs(v), 1.0);
	float bar = step(abs(v - sin(id * 2.3) * 0.7), 0.25) * step(0.25, cell) * step(cell, 0.7);
	return max(stem, bar);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) / max(open, 0.001);
	float a = atan(p.y, p.x + 0.00001);
	float rings = line_at(r, 0.95, 0.025) + line_at(r, 0.7, 0.018) + line_at(r, 0.42, 0.018);
	float marks = runes(a + game_time * 0.8, r, 0.82, 16.0) + runes(a - game_time * 1.1, r, 0.56, 11.0);
	float sweep = line_at(r, 0.95, 0.06) * pow(fract(a / TAU - game_time * 0.9), 6.0);
	float stars = 0.0;
	for (int i = 0; i < 7; i++) {
		float angle = float(i) * 2.39996 + 0.5;
		float far = 0.18 + 0.075 * float(i);
		vec2 q = p / max(open, 0.001) - vec2(cos(angle), sin(angle)) * far;
		float glint = max(exp(-abs(q.x) * 90.0) * exp(-abs(q.y) * 18.0), exp(-abs(q.y) * 90.0) * exp(-abs(q.x) * 18.0));
		stars += (glint + exp(-dot(q, q) * 1500.0)) * step(out_share, (float(i) + 0.5) / 7.0);
	}
	vec3 col = deep_color.rgb * marks * 0.9 + light_color.rgb * rings * 0.8 + core_color.rgb * (sweep + stars);
	ALBEDO = col * (1.0 - smoothstep(0.6, 1.0, out_share)) * (1.0 - step(1.05, r)) * step(0.001, open);
	ALPHA = 1.0;
}
