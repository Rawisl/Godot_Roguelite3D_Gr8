shader_type spatial;
// One accretion disk of the Arcane Singularity, drawn on a flat plane two metres wide (scaled by
// SingularityFx): a bright inner edge fading out through magenta into deep violet, with spiral arms of
// gas, thin ring lines and fine grain. The pattern turns by game_time, faster near the middle; direction
// sets which way. Adds light, never hides what is behind it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 hot_color : source_color = vec4(1.0, 0.93, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.25, 0.85, 1.0);
uniform vec4 cold_color : source_color = vec4(0.3, 0.07, 0.72, 1.0);
// Inner edge of the disk, as a part of its outer radius.
uniform float inner = 0.42;
uniform float arms = 3.0;
uniform float twist = 5.0;
// +1 or -1: the way the disk turns.
uniform float direction = 1.0;
uniform float spin_speed = 0.5;
uniform float game_time = 0.0;
uniform float seed = 0.0;
uniform float brightness = 1.5;
uniform float fade = 1.0;

varying vec2 local_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 7.7) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float r = length(local_xz);
	float rr = clamp((r - inner) / max(1.0 - inner, 0.001), 0.0, 1.0);
	float heat = 1.0 - rr;
	float ang = atan(local_xz.y, local_xz.x + 0.00001) * direction;
	float turn = game_time * spin_speed * TAU * (1.0 + 0.7 * heat);
	float swirl = ang - turn + twist * rr;
	float bands = 0.5 + 0.5 * sin(swirl * arms);
	float grain = vnoise(vec2(swirl * 2.2, rr * 9.0));
	float lines = 0.8 + 0.2 * sin(rr * 42.0 + seed);
	float edge_in = smoothstep(0.0, 0.05, r - inner);
	float edge_out = 1.0 - smoothstep(0.7, 1.0, r);
	float glow = pow(max(heat, 0.0001), 2.2) * 1.5 + 0.22;
	float lit = glow * mix(0.5, 1.0, bands) * mix(0.55, 1.0, grain) * lines * edge_in * edge_out;
	vec3 col = mix(cold_color.rgb, mid_color.rgb, smoothstep(0.0, 0.65, heat));
	col = mix(col, hot_color.rgb, smoothstep(0.6, 1.0, heat));
	// Capped, so a bad value in one of the factors cannot flood the screen.
	ALBEDO = clamp(col * lit * brightness * fade, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
