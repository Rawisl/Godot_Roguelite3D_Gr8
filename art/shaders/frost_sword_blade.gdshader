shader_type spatial;
// What always lies on the ice sword's blade, on one quad along it (sword_blade.gd): a thin cold shine that
// follows the steel, brightest at the tip, and a little mist that hangs behind and sinks.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/frost_sword.gdshaderinc"
#include "res://art/shaders/sword_fx_blade.gdshaderinc"

// Metres: how far the shine reaches off the blade, how wide the tip's glow is, how far the mist hangs.
uniform float shine_width = 0.055;
uniform float tip_size = 0.26;
uniform float mist_reach = 0.32;
uniform float shine_alpha : hint_range(0.0, 1.0) = 0.34;
uniform float tip_alpha : hint_range(0.0, 1.0) = 0.65;
uniform float mist_alpha : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	float v = clamp(at.y / max(blade_length, 0.001), 0.0, 1.0);
	float strong = min(power, 1.8);
	float d = from_blade(at);
	float creep = 0.85 + 0.15 * sin(at.y * 5.0 - clock * 1.6);
	float shine = exp(-d / shine_width) * creep * mix(0.35, 1.0, v) * smoothstep(-0.06, 0.1, at.y) * shine_alpha * strong;

	float to_tip = length(at - vec2(0.0, blade_length));
	float breath = 0.85 + 0.15 * sin(clock * 2.1);
	float glow = pow(clamp(1.0 - to_tip / tip_size, 0.0, 1.0), 2.4) * tip_alpha * breath * strong;

	// The mist lies where the blade was a moment ago and sinks from it.
	float hung = 0.0;
	vec2 lean = mix(lag_a, lag_b, v) - up * 0.1;
	for (int i = 0; i < 3; i++) {
		hung = max(hung, 1.0 - from_blade(at - lean * float(i) * 0.5) / mist_reach);
	}
	float cloud = texture(noise_tex, at * 0.55 + up * clock * 0.1 + vec2(0.3, clock * 0.05)).r;
	float mist = smoothstep(0.35, 0.95, cloud) * clamp(hung, 0.0, 1.0) * mix(0.4, 1.0, v) * mist_alpha * strong;

	vec4 acc = vec4(mix(ice_color.rgb, mist_color.rgb, cloud) * mist, mist * 0.65);
	shine = clamp(shine, 0.0, 1.0);
	acc = vec4(ice_ramp(0.35 + shine * 0.5) * shine, shine * 0.45) + acc * (1.0 - shine * 0.45);
	glow = clamp(glow, 0.0, 1.0);
	acc = vec4(ice_ramp(0.5 + glow * 0.6) * glow, glow * 0.6) + acc * (1.0 - glow * 0.6);
	acc *= smoothstep(0.0, 0.16, over_floor) * step(0.01, power);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
