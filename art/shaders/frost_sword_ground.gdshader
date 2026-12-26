shader_type spatial;
// The cold that runs out over the ground under the ice sword's crystals (frost_burst.gd): a quad with UV in metres
// from the commander. Rime with bright veins covers the circle behind the front, blue dust rolls outward over it,
// and once it has lain its time it thins into holes, the inside first. The rim stays longest, so the circle can be
// read.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/frost_sword.gdshaderinc"

uniform float age = 0.0;
uniform float grow_time = 0.45;
uniform float radius = 4.5;
// Seconds the ice lies whole at one place, how long it takes to go after that, and the dust over it.
uniform float lie_time = 0.0;
uniform float rime_time = 0.95;
uniform float dust_time = 1.2;
uniform float seed = 0.0;

varying vec2 p;

void vertex() {
	p = UV;
}

void fragment() {
	float r = length(p);
	vec2 way = p / max(r, 0.001);
	float front = age / grow_time * radius;
	float lived = age - r / radius * grow_time;
	float lump = texture(noise_tex, p * 0.21 + seed).r;
	// Laid across the lumps, so the two together do not repeat over the circle.
	float vein = texture(noise_tex, mat2(vec2(0.27, 0.2), vec2(-0.2, 0.27)) * p + seed * 1.3).g;
	float inside = 1.0 - smoothstep(radius - 0.25, radius + 0.15, r + (lump - 0.5) * 0.5);
	float reached = smoothstep(0.0, 0.05, lived);

	float rime_age = clamp((lived - lie_time) / rime_time, 0.0, 1.0);
	float rime = inside * reached * (1.0 - smoothstep(lump * 0.6, lump * 0.6 + 0.4, rime_age)) * smoothstep(0.25, 0.95, r);
	// They glare as the ice comes up and are quieter while it lies.
	float veins = smoothstep(0.72, 0.95, vein) * rime * smoothstep(0.3, 0.62, lump) * mix(1.0, 0.6, smoothstep(0.35, 0.9, lived));
	float hem = exp(-abs(r + (lump - 0.5) * 0.5 - radius + 0.12) * 7.0) * reached * (1.0 - smoothstep(0.55, 1.0, rime_age));

	float dust_age = clamp(lived / dust_time, 0.0, 1.0);
	float cloud = texture(noise_tex, p * 0.26 - way * dust_age * 0.28 + seed * 2.0).r;
	float hole = mix(0.22, 0.75, dust_age);
	float dust = smoothstep(hole, hole + 0.35, cloud) * smoothstep(0.0, 0.1, lived) * (1.0 - smoothstep(radius - 0.2, radius + 1.0, r))
			* smoothstep(0.3, 1.1, r) * (1.0 - dust_age) * 0.6;
	// The front pushes a brighter roll of dust before it.
	float roll = exp(-abs(r - front) * 2.4) * step(age, grow_time * 1.15) * mix(0.4, 1.0, cloud) * (1.0 - smoothstep(radius, radius + 0.8, r));

	vec4 acc = vec4(ice_ramp(0.45 + veins * 0.5) * rime * 0.5, rime * 0.46);
	float lines = clamp(veins * 0.8 + hem * 0.7, 0.0, 1.0);
	acc = vec4(ice_ramp(0.9) * lines, lines * 0.7) + acc * (1.0 - lines * 0.7);
	float all_dust = clamp(dust + roll * 0.7, 0.0, 1.0);
	acc = vec4(mix(ice_color.rgb, mist_color.rgb, 0.3 + cloud * 0.6 + roll * 0.3) * all_dust, all_dust * 0.65) + acc * (1.0 - all_dust * 0.65);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
