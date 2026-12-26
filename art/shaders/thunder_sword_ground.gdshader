shader_type spatial;
// What the lightning sword's last blow leaves on the ground (thunder_strike.gd), flat pieces with UV in metres
// from their middle. UV2: x the delay in seconds, y a number of its own, less than 0 for the wave.
// - Where the blade came down: pointed rays that open from there and are gone, then a black mark with cracks that
//   glow violet for a moment and stays longest.
// - The wave: thin crooked lines of lightning that run outward over the ground from the middle, and the violet
//   light they throw on it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform vec4 scorch_color : source_color = vec4(0.035, 0.025, 0.06, 1.0);
// Seconds since it struck and a number of its own. Instances of a MultiMesh (thunder_columns.gd) have theirs in
// INSTANCE_CUSTOM x and y, which a plain mesh reads as 0.
uniform float age = 0.0;
uniform float ray_time = 0.26;
uniform float wave_time = 0.42;
uniform float scorch_time = 2.4;
uniform float mark_size = 1.08;
uniform float wave_size = 4.2;
uniform float seed = 0.0;

varying vec2 p;
varying flat vec2 own;
varying flat float now;
varying flat float lot;

void vertex() {
	p = UV;
	own = UV2;
	now = age + INSTANCE_CUSTOM.x;
	lot = seed + INSTANCE_CUSTOM.y;
}

void fragment() {
	float lived = now - own.x;
	float r = length(p);
	float jump = floor(clock * jumps);
	vec4 acc = vec4(0.0);
	if (own.y < 0.0) {
		float t = clamp(lived / wave_time, 0.0, 1.0);
		float front = wave_size * (1.0 - pow(1.0 - t, 2.0));
		float back = front - mix(0.6, 1.9, t);
		float ring = smoothstep(back, mix(back, front, 0.6), r) * (1.0 - smoothstep(front - 0.12, front, r));
		// Lines of equal height of a cloud: closed, crooked loops, like the edge of spilt water.
		float level = texture(noise_tex, p * 0.115 + lot).r + (texture(noise_tex, p * 0.4 + lot).b - 0.5) * 0.1;
		float line = abs(fract(level * 3.0 - t * 0.35) - 0.5);
		float fade = 1.0 - smoothstep(0.45, 1.0, t);
		acc = bolt(line * 2.2, 0.075 * fade, 0.1) * ring * fade;
		float light = (1.0 - smoothstep(0.0, wave_size, r)) * pow(1.0 - t, 1.5) * 0.4;
		acc = over(acc, vec4(rim_color.rgb * light, light * 0.45));
		acc *= step(0.0, lived) * step(t, 0.999);
	} else {
		float turn = atan(p.y, p.x) / 6.2831853;
		float q = r / mark_size;
		// The mark: black in the middle, with cracks that run out of it and one ragged ring round it.
		float s = clamp(lived / scorch_time, 0.0, 1.0);
		float lump = texture(noise_tex, p * 0.5 + own.y * 7.0).r;
		float crooked = turn + (texture(noise_tex, p * 0.42 + own.y).r - 0.5) * 0.3;
		float cell = crooked * 9.0;
		float spoke = abs(fract(cell + own.y) - 0.5) * 2.0;
		float own_long = texture(noise_tex, vec2(mod(floor(cell + own.y), 9.0) * 0.171, own.y)).b;
		float crack = smoothstep(1.0 - 0.17 / max(q, 0.12), 1.0, spoke) * (1.0 - smoothstep(0.55 + own_long * 0.35, 0.75 + own_long * 0.35, q));
		float hoop = 1.0 - smoothstep(0.0, 0.07, abs(q - 0.52 - (lump - 0.5) * 0.35));
		float burnt = 1.0 - smoothstep(0.12, 0.5, q + (lump - 0.5) * 0.4);
		float dark = clamp(max(burnt * 0.8, max(crack * 0.85, hoop * 0.6)), 0.0, 1.0) * smoothstep(0.02, 0.08, lived) * (1.0 - smoothstep(0.55, 1.0, s));
		acc = vec4(scorch_color.rgb * dark, dark);
		float hot = max(crack, hoop * 0.7) * (1.0 - smoothstep(0.1, 0.75, lived)) * step(0.0, lived);
		acc = over(vec4(mix(rim_color.rgb, bolt_color.rgb, hot) * hot, hot * 0.4), acc);
		// The rays that open from the foot.
		float t = clamp(lived / ray_time, 0.0, 1.0);
		float many = turn * 15.0 + own.y * 3.0;
		float which = texture(noise_tex, vec2(mod(floor(many), 15.0) * 0.093, own.y + jump * 0.03)).b;
		float ray = 1.0 - abs(fract(many) - 0.5) * 2.0;
		float long = mix(0.35, 1.15, which) * mix(0.55, 1.0, smoothstep(0.0, 0.4, t));
		float a = smoothstep(0.0, 0.35, ray - q / long) * (1.0 - smoothstep(0.4, 1.0, t)) * step(0.0, lived);
		float heart = exp(-q * q * 14.0) * (1.0 - t) * step(0.0, lived);
		a = clamp(a + heart, 0.0, 1.0);
		acc = over(vec4(mix(rim_color.rgb, core_color.rgb * core_gain, clamp(1.15 - q * 0.9 / max(long, 0.1) + heart, 0.0, 1.0)) * a, a * 0.85), acc);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
