shader_type spatial;
// A cut of the fire sword: a band laid along the way the blade really went (sword_cut.gd), also the band of
// fire that winds round the commander in the blast before the last blow.
// UV.x runs along the cut (0 where it starts, 1 where it will end), UV.y across it (0 at the guard, 1 at the
// blade's edge, past 1 the flames it throws out), UV2.x is the clock when the blade passed that
// point, UV2.y a number of its own for each sheet of a cut that has more than one.
// - Shape: a crescent, thick in the middle and drawn to a point at both ends. While the blade still moves the
//   end at the blade stays open (cut_end is how far it has come) and `closed` draws it to a point after.
// - Strands: noise stretched along the cut tears it into brush strokes with gaps between them.
// - Heat: a white-yellow edge, an orange body, red and soot toward the tail; each point cools from the moment
//   the blade passed it, over `life` seconds, and the gaps eat it up as it does.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/fire_sword.gdshaderinc"

uniform float life = 0.45;
uniform float cut_end = 1.0;
uniform float closed = 1.0;
uniform float seed = 0.0;
// Part of the band's width the crescent fills at its thickest.
uniform float depth : hint_range(0.0, 1.0) = 0.8;
uniform float end_power = 0.75;
// How many strands lie across the band, how long they run along it, and how deep the gaps cut.
uniform float strands = 1.5;
uniform float strand_length = 0.55;
uniform float gaps = 0.9;
uniform float edge_width = 0.05;
uniform float edge_power = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float strength = 1.0;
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
	float tail = pow(smoothstep(0.0, 0.5, u), end_power);
	float head = pow(smoothstep(0.0, 0.42, 1.0 - u), end_power);
	// The end at the blade is round, not square.
	float lead = sqrt(clamp((1.0 - u) * 9.0, 0.0, 1.0));
	float thick = tail * mix(lead, head, closed);
	float inner = 1.0 - max(depth * thick, 0.001);
	float k = clamp((band.y - inner) / max(1.0 - inner, 0.001), 0.0, 1.0);

	vec2 p = vec2(band.x * strand_length + seed + sheet, band.y * strands + seed * 1.7);
	float broad = texture(noise_tex, p + vec2(-clock * 0.25, 0.0)).r;
	float fine = texture(noise_tex, p * vec2(1.7, 3.1) + vec2(-clock * 0.4, 0.37)).g;
	float s = broad * 0.62 + fine * 0.38;

	// Flames thrown past the edge, only where a strand reaches it.
	float lick = (band.y - 1.0) / max(0.24 * thick * s, 0.001);
	float inside = step(inner, band.y) * smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.55, 1.0, lick)) * smoothstep(0.0, 0.08, thick);
	float at_blade = exp(-(1.0 - u) * 7.0) * (1.0 - closed);
	float heat = 0.12 + k * 0.58 + (s - 0.5) * gaps + at_blade * 0.3 - age * mix(1.05, 0.75, s) - max(lick, 0.0) * 0.3;
	float a = inside * smoothstep(0.0, 0.16, heat);

	float edge = exp(-abs(band.y - 1.0) / edge_width) * smoothstep(0.0, 0.25, thick) * (1.0 - smoothstep(0.35, 0.85, age))
			* mix(0.55, 1.0, fine) * edge_power;
	edge = clamp(edge, 0.0, 1.0);

	vec3 rgb = fire_ramp(heat);
	float blue = smoothstep(0.56, 0.74, fine) * smoothstep(0.15, 0.35, k) * (1.0 - smoothstep(0.65, 0.9, k)) * (1.0 - age) * cool_share;
	rgb = mix(rgb, cool_color.rgb, blue);
	rgb = mix(rgb, tint.rgb * max(max(rgb.r, rgb.g), rgb.b), tint.a);
	float cover = a * fire_cover(heat);
	vec4 acc = vec4(rgb * a, cover);
	acc = vec4(fire_ramp(0.62 + edge * 0.4) * edge, edge * 0.8) + acc * (1.0 - edge * 0.8);
	acc *= strength * smoothstep(0.0, 0.14, over_floor);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
