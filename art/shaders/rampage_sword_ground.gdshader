shader_type spatial;
// What Ma Kiếm leaves on the ground, on one flat quad whose UV is metres from its middle.
// blow 1, where the last blow lands: a flash that dies at once, cracks that glow mint, shrink back and go out, and a
//   broken ring of black smoke that runs out ahead of it all.
// blow 0, under a unit that fights for the commander: a pool of ink with a mint rim; the rim is a clock that runs
//   down over the seconds the unit has left (1 to 0). One MultiMesh draws them all (ally_pools.gd); INSTANCE_CUSTOM: x the
//   radius, y a number of its own, z how far it has spread and w the share of its time that is left.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/rampage_sword.gdshaderinc"

uniform float blow = 1.0;
uniform float radius = 4.0;
uniform float age = 0.0;
uniform float seed = 0.0;

varying vec2 at;
varying flat vec4 own;

void vertex() {
	own = INSTANCE_CUSTOM;
	at = UV * (blow > 0.5 ? 1.0 : own.x);
}

float crack_lines(vec2 p) {
	float turn = atan(p.y, p.x) / 6.2831853;
	float r = length(p);
	float bend = (texture(noise_tex, p * 0.16 + seed).r - 0.5) * 0.22;
	float rays = texture(noise_tex, vec2(turn * 2.0 + bend + seed, 0.13 + seed * 0.7)).g;
	float cells = texture(noise_tex, p * 0.24 + seed * 1.9).g;
	return max(smoothstep(0.72, 0.92, rays) * smoothstep(0.12, 0.4, r), smoothstep(0.8, 0.96, cells));
}

void fragment() {
	float r = length(at);
	float turn = atan(at.y, at.x) / 6.2831853;
	vec4 acc = vec4(0.0);
	if (blow > 0.5) {
		float flash = exp(-r * r / mix(2.2, 0.5, clamp(age * 5.0, 0.0, 1.0))) * (1.0 - smoothstep(0.02, 0.24, age));
		float haze = clamp(1.0 - r / (radius * 0.95), 0.0, 1.0);
		haze = haze * haze * (1.0 - smoothstep(0.0, 0.34, age)) * 0.6;
		float hold = mix(radius * 0.5, 0.35, smoothstep(0.12, 0.6, age));
		float lines = crack_lines(at) * (1.0 - smoothstep(hold * 0.55, hold, r));
		float glow = lines * (1.0 - smoothstep(0.22, 0.62, age));
		float scar = crack_lines(at) * (1.0 - smoothstep(radius * 0.2, radius * 0.42, r)) * smoothstep(0.2, 0.45, age) * (1.0 - smoothstep(0.7, 1.3, age));
		acc = under_ink(acc, scar * 0.75);
		// The ring breaks into clumps as it runs.
		float run = 1.0 - pow(1.0 - clamp(age / 0.42, 0.0, 1.0), 2.6);
		float at_ring = radius * run;
		float clump = texture(noise_tex, vec2(turn * 3.0 + seed, r * 0.1 - age * 0.25)).r;
		float band = 1.0 - abs(r - at_ring + (clump - 0.5) * 0.7) / mix(0.75, 0.42, run);
		float ring = smoothstep(0.0, 0.5, band) * smoothstep(mix(0.2, 0.62, run), mix(0.45, 0.85, run), clump) * (1.0 - smoothstep(0.28, 0.6, age));
		acc = under_ink(acc, clamp(ring, 0.0, 1.0) * 0.85);
		float light = clamp(flash * 1.3 + glow, 0.0, 1.0);
		acc = vec4(mint_ramp(0.45 + light * 0.6) * light, light * 0.75) + acc * (1.0 - light * 0.75);
		acc.rgb += jade_color.rgb * haze;
	} else {
		float edge = own.x * own.z * mix(0.82, 1.06, texture(noise_tex, vec2(turn * 2.0 + own.y, clock * 0.05)).r);
		float cloud = texture(noise_tex, at * 0.35 + vec2(own.y, clock * 0.06)).r;
		float pool = (1.0 - smoothstep(edge - 0.32, edge, r)) * mix(0.55, 0.9, cloud);
		acc = under_ink(acc, pool);
		float rim = exp(-abs(r - own.x * own.z * 0.98) * 26.0);
		float shown = 1.0 - smoothstep(own.w - 0.004, own.w + 0.004, fract(turn + 0.75));
		float a = rim * mix(0.12, 1.0, shown);
		acc = vec4(mint_ramp(0.4 + rim * 0.5) * a, a * 0.5) + acc * (1.0 - a * 0.5);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
