shader_type spatial;
// A cut of Ma Kiếm: one stroke of a wide brush, laid along the way the blade really went (sword_cut.gd).
// UV.x runs along the cut (0 where it starts, 1 where it will end), UV.y across it (0 at the guard, 1 at the edge,
// past 1 what the edge throws out), UV2.x is the clock when the blade passed that point, UV2.y a number for each
// sheet of a cut that has more than one.
// - The light: white in the middle, mint and jade towards its rims, drawn out in the hairs of the brush. It goes out
//   first (light_time after the blade passed), so it seems to run after the blade.
// - The ink: a black rim along the outside, thick here and thin there, its hairs coming apart at both ends. It stays
//   for the rest of life, draws in to a thin line and crumbles.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/rampage_sword.gdshaderinc"

uniform float life = 0.5;
uniform float light_time = 0.2;
uniform float cut_end = 1.0;
uniform float closed = 1.0;
uniform float seed = 0.0;
uniform float cut_length = 4.0;
uniform float band_width = 1.4;
// Where the light ends and the ink begins across the cut, and how far out the ink reaches.
uniform float ink_from = 0.82;
uniform float ink_to = 1.12;
uniform float ink_alpha : hint_range(0.0, 1.0) = 0.94;
uniform float light_alpha : hint_range(0.0, 1.0) = 0.9;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// World height of the ground: the band thins out over it instead of being cut by it.
uniform float floor_y = -1000.0;

varying vec2 band;
varying float born;
varying flat float sheet;
varying float over_floor;

void vertex() {
	band = UV;
	born = UV2.x;
	sheet = UV2.y;
	over_floor = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - floor_y;
}

void fragment() {
	float u = clamp(band.x / max(cut_end, 0.001), 0.0, 1.0);
	float v = band.y;
	float passed = clock - born;
	float x = band.x * cut_length;
	float s = seed + sheet;

	// The hairs of the brush: long along the cut, thin across it.
	float hair = texture(noise_tex, vec2(x * 0.045 + s, v * band_width * 1.9 + s * 1.7)).g;
	float fine = texture(noise_tex, vec2(x * 0.11 + s * 3.1, v * band_width * 4.6)).r;
	float blot = texture(noise_tex, vec2(x * 0.16 + s * 2.3, 0.37 + s)).r;
	float brush = hair * 0.6 + fine * 0.4;

	// A brush set down and lifted: the stroke swells from nothing and runs out in hairs.
	float tail = smoothstep(0.0, 0.34, u);
	float head = mix(1.0, smoothstep(0.0, 0.3, 1.0 - u), closed);
	float thick = tail * mix(1.0, head, 0.85);
	float ends = min(smoothstep(0.0, 0.2, u), mix(1.0, smoothstep(0.0, 0.16, 1.0 - u), closed));
	float parted = smoothstep(0.62, 0.3, ends) * 0.75;

	// The light.
	float dim = clamp(passed / light_time, 0.0, 1.0);
	float inner = mix(ink_from - 0.06, 0.16, thick) + (hair - 0.5) * 0.14;
	float middle = mix(ink_from, 0.56, thick);
	float inside = smoothstep(inner, inner + 0.12, v) * (1.0 - smoothstep(ink_from + 0.02, ink_from + 0.14, v + (fine - 0.5) * 0.12));
	float left = 1.0 - smoothstep(0.35, 1.0, dim + (0.55 - brush) * 0.7 + parted * 0.4);
	float heat = 1.0 - abs(v - middle) / max(0.42 * thick, 0.06);
	heat = clamp(heat * 0.75 + (brush - 0.35) * 0.75, 0.0, 1.0) * mix(1.0, 0.45, dim);
	float light = inside * left * smoothstep(0.02, 0.12, thick) * light_alpha;
	vec3 glow_rgb = jade_color.rgb * exp(-abs(v - middle) * 4.2) * left * thick * 0.35;
	vec4 acc = vec4(mint_ramp(0.25 + heat * 0.95) * light + glow_rgb * step(v, 1.2), light * 0.72);

	// The ink.
	float age = clamp(passed / life, 0.0, 1.0);
	float drawn_in = smoothstep(0.15, 0.75, age);
	float from = mix(ink_from, 0.94, drawn_in) + (hair - 0.5) * 0.16;
	float to = mix(mix(1.0, ink_to, blot * 1.2), 1.02, drawn_in * 0.8) + (fine - 0.5) * 0.22;
	float ink = smoothstep(from, from + 0.05, v) * (1.0 - smoothstep(to - 0.03, to + 0.02, v)) * smoothstep(0.0, 0.1, thick);
	ink *= smoothstep(parted - 0.1, parted + 0.12, brush);
	float lump = texture(noise_tex, vec2(x * 0.3 + s, v * band_width * 1.1 + s)).b;
	float gone = smoothstep(0.45, 1.0, age);
	ink *= smoothstep(gone - 0.04, gone + 0.1, lump * 0.75 + brush * 0.35);
	acc = under_ink(acc, clamp(ink, 0.0, 1.0) * ink_alpha);

	acc.rgb = mix(acc.rgb, tint.rgb * max(max(acc.r, acc.g), acc.b), tint.a);
	acc *= smoothstep(0.0, 0.14, over_floor);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
