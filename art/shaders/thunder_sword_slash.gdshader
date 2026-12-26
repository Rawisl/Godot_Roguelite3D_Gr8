shader_type spatial;
// A cut of the lightning sword: broken lines of lightning on a band laid along the way the blade really went
// (sword_cut.gd). UV.x runs along the cut (0 where it starts, 1 where it will end), UV.y across it (0 at the
// guard, 1 at the edge), UV2.x is the clock when the blade passed that point, UV2.y a number for each sheet.
// - The main line keeps near the edge and hooks outward at both ends; thinner branches fork off it to both sides.
// - They flash, jump from shape to shape and break up within life seconds, which is short: between two cuts
//   nothing is left but a few sparks.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform float life = 0.2;
uniform float cut_end = 1.0;
uniform float closed = 1.0;
uniform float seed = 0.0;
uniform float cut_length = 4.0;
uniform float band_width = 1.4;
// Metres: half the main line's thickness, how far it strays, how far its glow reaches.
uniform float line_width = 0.055;
uniform float wander = 0.2;
uniform float glow_reach = 0.16;
// Where across the band the main line lies.
uniform float line_at : hint_range(0.0, 1.0) = 0.88;
uniform int branches : hint_range(0, 6) = 5;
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
	float age = clamp((clock - born) / life, 0.0, 1.0);
	float along = band.x * cut_length;
	float side = band.y * band_width;
	float jump = floor(clock * jumps) + seed * 17.0 + sheet * 5.0;
	float behind = (cut_end - band.x) * cut_length;

	float tail = smoothstep(0.0, 0.3, u);
	float head = mix(1.0, smoothstep(0.0, 0.25, 1.0 - u), closed);
	float thick = tail * head;
	// The ends hook outward past the edge.
	float hook = (pow(1.0 - tail, 2.0) + pow(1.0 - head, 2.0)) * 0.16;
	float middle = (line_at + hook) * band_width + stray(along, seed * 9.0 + sheet, jump) * wander;
	// It breaks up where the noise is low, more and more of it.
	float torn = texture(noise_tex, vec2(along * 0.42 + seed * 5.0, jump * 0.057 + sheet)).b;
	float whole = smoothstep(age * 1.25 - 0.2, age * 1.25 - 0.05, torn);
	float shine = (1.0 - age * age) * whole;

	float d = abs(side - middle);
	vec4 acc = bolt(d, line_width * mix(0.25, 1.0, thick) * mix(1.15, 0.5, age), glow_reach * mix(0.4, 1.0, thick)) * shine;

	// A second strand that winds round the first.
	float twin = middle - 0.07 + stray(along * 1.7, seed * 3.0 + 4.0, jump + 3.0) * wander * 1.3;
	acc = over(acc, bolt(abs(side - twin), line_width * 0.42 * thick, 0.05) * shine * smoothstep(0.35, 0.45, torn + 0.15));

	for (int i = 0; i < branches; i++) {
		float n = float(i) + 1.0;
		float from = (n - 0.35) / (float(branches) + 0.5) + (texture(noise_tex, vec2(n * 0.213 + seed, 0.77)).b - 0.5) * 0.12;
		float run = band.x - from;
		float long = mix(0.1, 0.22, texture(noise_tex, vec2(n * 0.371 + seed, 0.13)).b);
		float t = run / long;
		if (t < 0.0 || t > 1.0) {
			continue;
		}
		float lean = (i % 2 == 0 ? -1.0 : 0.55) * mix(0.35, 0.75, texture(noise_tex, vec2(n * 0.519 + seed, 0.41)).b);
		float at_branch = middle + lean * t * long * cut_length * 0.9 + stray(along * 1.6, n + seed * 7.0, jump) * wander * t;
		acc = over(acc, bolt(abs(side - at_branch), line_width * 0.5 * (1.0 - t), 0.05 * (1.0 - t)) * shine * (1.0 - smoothstep(0.35, 0.75, age)));
	}

	// The flash at the blade itself: a veil over the band's width, gone at once.
	float veil = exp(-behind / 0.32) * (1.0 - closed) * smoothstep(0.05, 0.6, band.y) * (1.0 - smoothstep(1.0, 1.2, band.y)) * 0.75;
	acc = over(acc, vec4(mix(rim_color.rgb, bolt_color.rgb, veil) * veil, veil * 0.55));
	// A violet shade behind the lines, so they stand out on bright ground.
	float shade = exp(-d / 0.3) * thick * (1.0 - smoothstep(0.3, 0.9, age)) * 0.42;
	acc = over(acc, vec4(deep_color.rgb * shade, shade));

	acc.rgb = mix(acc.rgb, tint.rgb * max(max(acc.r, acc.g), acc.b), tint.a);
	acc *= smoothstep(0.0, 0.14, over_floor) * (1.0 - smoothstep(1.2, 1.26, band.y)) * smoothstep(0.0, 0.05, band.y);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
