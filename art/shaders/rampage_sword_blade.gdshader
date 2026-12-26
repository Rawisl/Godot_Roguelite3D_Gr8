shader_type spatial;
// The black air that always lies round the blade of Ma Kiếm, drawn on one quad that faces the camera and lies along
// the blade (sword_blade.gd): smoke that hugs the steel, tongues of it that peel off, lean up and trail behind the
// blade as it moves, and a thin mint light on the steel that only shows as the sword flares up.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/rampage_sword.gdshaderinc"
#include "res://art/shaders/sword_fx_blade.gdshaderinc"

// Metres: how far the smoke lies round the steel, how high its tongues rise, half the width of the light.
uniform float smoke_width = 0.2;
uniform float smoke_rise = 0.36;
uniform float light_width = 0.05;
// Share of the light on the steel while the sword is calm: black steel, a hint of mint.
uniform float calm_light : hint_range(0.0, 1.0) = 0.03;
uniform float smoke_alpha : hint_range(0.0, 1.0) = 0.8;
uniform float light_alpha : hint_range(0.0, 1.0) = 0.8;
uniform float flow_speed = 0.8;

void fragment() {
	float v = clamp(at.y / max(blade_length, 0.001), 0.0, 1.0);
	float d = from_blade(at);
	float beat = texture(noise_tex, vec2(at.y * 0.7 - clock * 0.5, clock * 0.21)).r;

	vec2 lean = up * smoke_rise * mix(0.55, 1.35, beat) + mix(lag_a, lag_b, v) * 1.15;
	float body = 0.0;
	for (int i = 0; i < 5; i++) {
		float h = float(i) * 0.25;
		float near = 1.0 - from_blade(at - lean * h) / (smoke_width * (1.0 - h * 0.45));
		body = max(body, near - h * 0.4);
	}
	vec2 rise = normalize(lean + vec2(0.0001, 0.0002));
	vec2 grain = vec2(dot(at, vec2(rise.y, -rise.x)), dot(at, rise));
	float curl = (texture(noise_tex, grain * 0.5 - vec2(0.0, clock * 0.2)).b - 0.5) * 0.3;
	float wisps = texture(noise_tex, vec2(grain.x * 1.25 + curl, grain.y * 0.5 - clock * flow_speed * 0.45)).r * 0.6
			+ texture(noise_tex, vec2(grain.x * 2.9 + curl * 2.0, grain.y * 1.1 - clock * flow_speed)).g * 0.4;
	float smoke = body * 1.2 + (wisps - 0.62) * 1.7 * smoothstep(0.0, 0.3, body);
	// On the steel itself it is thin, so the sword still reads as one.
	float over_steel = mix(0.45, 1.0, smoothstep(0.03, 0.12, d));
	float cover = smoothstep(0.05, 0.5, smoke) * smoke_alpha * over_steel * min(power, 1.2);

	float flash = clamp(power - 0.85, 0.0, 1.0);
	float shine = exp(-d / light_width) * mix(calm_light, 1.0, flash) * light_alpha * mix(0.5, 1.2, beat);
	float halo = exp(-d / 0.16) * flash * 0.35;
	vec4 acc = vec4(jade_color.rgb * halo, 0.0);
	acc = under_ink(acc, clamp(cover, 0.0, 1.0));
	acc.rgb += mint_ramp(0.35 + shine * 0.6) * shine;
	acc *= smoothstep(0.0, 0.16, over_floor) * step(0.01, power);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
