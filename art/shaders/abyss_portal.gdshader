shader_type spatial;
// A tear in space (AbyssPortal): an upright slit with ragged burning edges and next to nothing behind it. It starts as a
// line and is pulled apart. Drawn on a quad.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.96, 0.86, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.04, 0.01, 0.07, 1.0);
// How wide it stands open at its middle, as a share of the quad, and how ragged its edge is.
uniform float widest : hint_range(0.1, 1.0) = 0.62;
uniform float ragged : hint_range(0.0, 0.5) = 0.16;
// Set by the script: how far it is open, its light, seconds.
uniform float open = 1.0;
uniform float lit = 0.0;
uniform float clock = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// The line comes first, from its middle to both ends, then the sides part.
	float tall = smoothstep(0.0, 0.25, open);
	float apart = mix(0.05, widest, smoothstep(0.15, 1.0, open));
	float lens = pow(max(1.0 - pow(abs(p.y) / max(tall, 0.01), 2.0), 0.0), 0.75);
	float torn = (noise(vec2(p.y * 5.0, sign(p.x) * 7.0 + clock * 0.7)) - 0.5) * ragged * 2.0 + (noise(vec2(p.y * 14.0 - clock * 1.6, sign(p.x) * 3.0)) - 0.5) * ragged;
	float edge = apart * lens * (1.0 + torn);
	float depth = edge - abs(p.x);
	if (lens <= 0.0 || depth < -0.12) {
		discard;
	}
	float line = 0.05 + 0.03 * lit;
	float rim = 1.0 - smoothstep(0.0, line, abs(depth));
	float halo = (1.0 - smoothstep(0.0, 0.12, -depth)) * step(depth, 0.0);
	float inside = step(0.0, depth);
	// What little can be seen in there turns and sinks away.
	float a = atan(p.y, p.x / max(apart, 0.05));
	float r = length(vec2(p.x / max(apart, 0.05), p.y));
	float swirl = noise(vec2(a * 1.6 + clock * 0.9 + r * 3.0, r * 4.0 - clock * 1.4));
	vec3 deep = mix(ink_color.rgb * 0.35, glow_color.rgb * 0.5, smoothstep(0.62, 0.95, swirl) * smoothstep(0.25, 1.0, r));
	vec3 color = mix(deep, glow_color.rgb * (1.0 + 0.6 * lit), max(rim, 1.0 - smoothstep(0.0, line * 4.0, depth)) * 0.9);
	color = mix(color, core_color.rgb, smoothstep(0.45, 1.0, rim));
	ALBEDO = mix(glow_color.rgb, color, inside);
	ALPHA = mix(halo * halo * 0.6, 1.0, inside) * smoothstep(0.0, 0.06, open);
}
