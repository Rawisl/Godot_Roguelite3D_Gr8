shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// A disc of burning ground: crusts drifting on molten rock, a hot rim, ragged at the edge.
uniform vec3 crust : source_color = vec3(0.28, 0.05, 0.02);
uniform vec3 hot : source_color = vec3(1.0, 0.45, 0.05);
uniform vec3 white : source_color = vec3(1.0, 0.85, 0.35);
uniform float fade = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float n = noise(p * 3.2 + vec2(seed, TIME * 0.35));
	float m = noise(p * 6.5 - vec2(TIME * 0.6, seed));
	float r = length(p) + (n - 0.5) * 0.28;
	float melt = smoothstep(0.42, 0.62, n * 0.7 + m * 0.5);
	vec3 c = mix(crust, hot, melt);
	c = mix(c, white, smoothstep(0.72, 0.95, m * n * 1.9));
	c = mix(c, hot, smoothstep(0.72, 0.9, r));
	ALBEDO = c;
	ALPHA = fade * (1.0 - smoothstep(0.86, 1.0, r)) * mix(0.72, 0.95, melt);
}
