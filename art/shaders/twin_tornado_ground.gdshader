shader_type spatial;
// What a whirlwind of the twin blades leaves on the ground under it, on one flat piece with UV in metres from its
// middle: the soft violet light it throws, dark arms that wind round its foot, and jagged broken rings that run
// outward one after another. As it ends a white-violet disc flashes and a deep blue ring runs out of it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/twin_tornado.gdshaderinc"

uniform float reach = 2.3;
uniform float spin = 1.7;
// Below 1 with "Reduce flashing".
uniform float power = 1.0;

varying vec2 p;
varying flat float now;
varying flat float grown;
varying flat float strike_age;

void vertex() {
	p = UV;
	now = own_clock(COLOR.a);
	grown = INSTANCE_CUSTOM.x;
	strike_age = INSTANCE_CUSTOM.y;
}

float jagged(float turn, float seed) {
	return texture(noise_tex, vec2(turn * 2.0 + seed, seed * 1.7)).b - 0.5 + (texture(noise_tex, vec2(turn * 5.0 - seed, 0.3)).g - 0.5) * 0.4;
}

void fragment() {
	float r = length(p);
	// Runs on the way the wind goes.
	float turn = atan(p.y, p.x) / 6.2831853;
	float alive = grown * (strike_age < 0.0 ? 1.0 : 1.0 - smoothstep(0.05, 0.35, strike_age));
	float light = pow(clamp(1.0 - r / reach, 0.0, 1.0), 2.0) * 0.55 * alive;
	vec4 acc = vec4(light_color.rgb * light, light * 0.35);

	float arms = texture(noise_tex, vec2(turn * 2.0 - now * spin * 2.0 + log(max(r, 0.05)) * 0.8, r * 0.35)).r;
	float dark = smoothstep(0.5, 0.75, arms) * smoothstep(0.35, 0.6, r) * (1.0 - smoothstep(0.75, 1.45, r)) * 0.75 * alive;
	acc = vec4(hollow_color.rgb * dark, dark) + acc * (1.0 - dark);

	for (int i = 0; i < 2; i++) {
		float t = fract(now * 1.15 + float(i) * 0.5);
		float beat = floor(now * 1.15 + float(i) * 0.5) * 0.37 + float(i) * 0.21;
		float off = abs(r - mix(0.55, 1.75, t) - jagged(turn, beat) * 0.3);
		float whole = smoothstep(0.3, 0.55, texture(noise_tex, vec2(turn + beat, t * 0.3)).r);
		float ring = (1.0 - smoothstep(0.015, mix(0.11, 0.04, t), off)) * whole * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.55, 1.0, t)) * alive;
		acc = vec4(mix(light_color.rgb, rim_color.rgb, 1.0 - t) * ring, ring * 0.6) + acc * (1.0 - ring * 0.6);
	}
	if (strike_age >= 0.0) {
		float t = clamp(strike_age / 0.16, 0.0, 1.0);
		float disc = (1.0 - smoothstep(mix(0.5, 1.0, t), mix(0.7, 1.35, t), r + jagged(turn, 0.4) * 0.25)) * (1.0 - t) * power;
		float q = clamp(strike_age / 0.6, 0.0, 1.0);
		float front = mix(0.5, reach, 1.0 - pow(1.0 - q, 2.4));
		float wave = smoothstep(front - mix(0.6, 0.18, q), front, r) * (1.0 - smoothstep(front, front + 0.05, r)) * (1.0 - smoothstep(0.35, 1.0, q));
		acc = vec4(mix(blue_color.rgb, light_color.rgb, 0.2) * wave, wave * 0.75) + acc * (1.0 - wave * 0.75);
		acc = vec4(mix(light_color.rgb, white_color.rgb * 1.3, disc) * disc, disc * 0.8) + acc * (1.0 - disc * 0.8);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
