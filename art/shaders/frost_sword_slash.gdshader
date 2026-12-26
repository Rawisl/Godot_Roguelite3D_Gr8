shader_type spatial;
// A cut of the ice sword: a band laid along the way the blade really went (sword_cut.gd).
// UV.x runs along the cut (0 where it starts, 1 where it will end), UV.y across it (0 at the guard, 1 at the
// bright edge, past 1 its glow), UV2.x is the clock when the blade passed that point, UV2.y a number for each
// sheet of a cut that has more than one: only main_sheet has the full white edge, so they read as one cut.
// - The band is a sheet of clear ice: white at the blade and along its outer edge, see-through inside, with
//   thin streaks along the way of the cut. It is gone soon after the blade has passed (dense_share of life).
// - What is left of it loosens into grey-blue mist that thins into holes and drifts back for the rest of life.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/frost_sword.gdshaderinc"

uniform float life = 0.7;
uniform float cut_end = 1.0;
uniform float closed = 1.0;
uniform float seed = 0.0;
uniform float cut_length = 4.0;
uniform float band_width = 1.4;
uniform float dense_share : hint_range(0.05, 1.0) = 0.34;
// How solid the clear inside, its streaks and the mist are.
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.2;
uniform float streak_alpha : hint_range(0.0, 1.0) = 0.6;
uniform float mist_alpha : hint_range(0.0, 1.0) = 0.62;
// Metres behind the blade that are white over the whole width.
uniform float white_length = 0.55;
uniform float edge_width = 0.035;
uniform float main_sheet = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// World height of the ground: the band thins out over it instead of being cut by it.
uniform float floor_y = -1000.0;

varying vec2 band;
varying float born;
varying flat float beside;
varying float over_floor;

void vertex() {
	band = UV;
	born = UV2.x;
	beside = step(0.01, abs(UV2.y - main_sheet));
	over_floor = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - floor_y;
}

void fragment() {
	float u = clamp(band.x / max(cut_end, 0.001), 0.0, 1.0);
	float age = clamp((clock - born) / life, 0.0, 1.0);
	float v = band.y;
	vec2 m = vec2(band.x * cut_length, v * band_width);
	float behind = (cut_end - band.x) * cut_length;

	// A fan at the blade, a crescent further back, drawn to a point at its start and, once closed, at its end.
	float tail = smoothstep(0.0, 0.4, u);
	float head = smoothstep(0.0, 0.25, 1.0 - u);
	float thick = tail * mix(1.0, head, closed);
	float inner = 1.0 - thick * mix(0.62, 1.0, exp(-behind * 1.1));
	float inside = smoothstep(inner - 0.02, inner + 0.3, v) * (1.0 - smoothstep(1.0, 1.02, v)) * smoothstep(0.0, 0.1, thick);

	float streak = texture(noise_tex, vec2(m.x * 0.10 + seed, m.y * 1.5 + seed * 1.7)).r;
	float fine = texture(noise_tex, vec2(m.x * 0.22 + seed * 3.1, m.y * 3.6)).g;
	float dense = 1.0 - smoothstep(0.45, 1.0, age / dense_share + (1.0 - streak) * 0.35);
	float at_blade = exp(-behind / white_length) * (1.0 - closed);
	float lines = smoothstep(0.5, 0.95, streak) * 0.7 + smoothstep(0.6, 0.95, fine) * 0.4;
	float body = inside * dense * clamp(fill_alpha + lines * streak_alpha + at_blade * mix(0.75, 0.35, beside) + v * v * 0.22, 0.0, 1.0);
	float light = 0.3 + lines * 0.45 + at_blade * 0.6 + v * v * 0.25;

	float edge = (exp(-abs(v - 1.0) * band_width / edge_width) + exp(-abs(v - 1.0) * band_width / 0.13) * 0.4)
			* dense * smoothstep(0.0, 0.25, thick) * mix(0.65, 1.0, fine) * mix(1.0, 0.3, beside);
	edge = clamp(edge, 0.0, 1.0);

	// The mist: clouds that open into holes as they age, a little wider than the band was.
	vec2 q = m * 0.34 + vec2(seed + clock * 0.05, seed * 0.7 - clock * 0.08);
	float cloud = texture(noise_tex, q + (texture(noise_tex, q * 0.6).b - 0.5) * 0.35).r;
	float hole = mix(0.1, 0.66, age);
	float mist = smoothstep(hole, hole + 0.6, cloud) * smoothstep(0.02, 0.3, age) * pow(1.0 - age, 0.8)
			* smoothstep(inner - 0.25, inner + 0.25, v) * (1.0 - smoothstep(0.9, 1.24, v)) * smoothstep(0.0, 0.3, thick) * mist_alpha;

	vec3 mist_rgb = mix(ice_color.rgb, mist_color.rgb, 0.35 + cloud * 0.65);
	vec4 acc = vec4(mist_rgb * mist, mist * 0.75);
	acc = vec4(ice_ramp(light) * body, body * 0.8) + acc * (1.0 - body * 0.8);
	acc = vec4(ice_ramp(0.75 + edge * 0.4) * edge, edge * 0.8) + acc * (1.0 - edge * 0.8);
	acc.rgb = mix(acc.rgb, tint.rgb * max(max(acc.r, acc.g), acc.b), tint.a);
	acc *= smoothstep(0.0, 0.14, over_floor);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
