shader_type spatial;
// What always lies on the lightning sword's blade, on one quad along it (sword_blade.gd): a dim violet shine, thin
// arcs that wind round the steel from guard to tip and never stop running, brighter where they pass in front of it,
// and now and then one that jumps further off the blade and is gone.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/thunder_sword.gdshaderinc"
#include "res://art/shaders/sword_fx_blade.gdshaderinc"

uniform float shine_width = 0.06;
uniform float shine_alpha : hint_range(0.0, 1.0) = 0.26;
uniform float arc_width = 0.016;
// Metres an arc leaves the blade by, how much of the blade it covers, and the share of the time it shows.
uniform float arc_reach = 0.17;
uniform float arc_span = 0.55;
// The arcs that wind round it: metres from the middle of the blade, and their thickness.
uniform float wind_reach = 0.2;
uniform float wind_width = 0.02;
uniform float busy : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	float strong = min(power, 2.0);
	float d = from_blade(at);
	float shine = exp(-d / shine_width) * shine_alpha * strong * mix(0.85, 1.1, texture(noise_tex, vec2(clock * 0.9, 0.2)).r);
	shine = clamp(shine, 0.0, 1.0);
	vec4 acc = vec4(mix(rim_color.rgb, bolt_color.rgb, shine) * shine, shine * 0.5);
	float jump = floor(clock * jumps * 0.7);
	// The arcs that wind round the blade.
	float v = clamp(at.y / max(blade_length, 0.001), 0.0, 1.0);
	float ends = smoothstep(-0.05, 0.06, at.y) * (1.0 - smoothstep(blade_length - 0.02, blade_length + 0.09, at.y));
	for (int i = 0; i < 3; i++) {
		float n = float(i);
		float turn = at.y * mix(5.2, 7.4, n * 0.5) - clock * mix(7.0, 10.5, fract(n * 0.618)) + n * 2.094;
		float bent = sin(turn) * wind_reach * mix(1.0, 0.45, v * v) + stray(at.y * 2.8, n * 2.3 + 0.7, jump + n * 5.0) * 0.1;
		float in_front = smoothstep(-0.55, 0.35, cos(turn));
		// Pulses run up it; between them it is thin but never out.
		float pulse = pow(0.5 + 0.5 * sin(at.y * 3.1 - clock * mix(9.0, 13.0, n * 0.5) + n * 1.9), 3.0);
		float wide = wind_width * mix(0.45, 1.35, pulse) * mix(0.35, 1.0, in_front) * ends * min(strong, 1.6);
		acc = over(bolt(abs(at.x - bent), wide, 0.028) * ends * mix(0.35, 1.0, in_front), acc);
	}
	for (int i = 0; i < 2; i++) {
		float n = float(i);
		// Each arc has its own beat: it shows for a few jumps, then rests.
		float beat = floor(clock * mix(3.2, 4.6, n) + n * 0.5);
		float pick = texture(noise_tex, vec2(beat * 0.237 + n * 0.41, 0.6)).b;
		float on = step(1.0 - busy * strong, texture(noise_tex, vec2(beat * 0.419, n * 0.37 + 0.1)).b);
		float from = pick * max(blade_length - arc_span, 0.0);
		float t = (at.y - from) / arc_span;
		if (on < 0.5 || t < 0.0 || t > 1.0) {
			continue;
		}
		float hump = sin(t * PI);
		float bent = (n > 0.5 ? 1.0 : -1.0) * hump * arc_reach * mix(0.3, 1.0, pick) + stray(at.y * 2.4, n * 3.0 + pick, jump) * 0.12 * hump;
		acc = over(bolt(abs(at.x - bent), arc_width * mix(0.5, 1.0, hump) * strong, 0.035) , acc);
	}
	acc *= smoothstep(0.0, 0.16, over_floor) * step(0.01, power);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
