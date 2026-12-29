shader_type spatial;
// A clear shell of fire, the same as its wings of fire, over a body of rings from the nose (UV.y 0) back (1).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	float back = UV.y;
	float a = UV.x * 6.28318;
	vec2 round_ = vec2(cos(a), sin(a));
	float swell = noise(vec3(round_ * 1.5, back * 4.0 - TIME * 4.0)) - 0.5;
	float n = noise(vec3(round_ * 2.6 + swell * 0.8, back * 6.0 - TIME * 8.0)) * 0.58
		+ noise(vec3(round_ * 6.0 - swell, back * 12.0 - TIME * 14.0)) * 0.42;
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	// Whole over the point, burning through along the sides, torn into tongues behind.
	float left = n + mix(0.42, 0.12, smoothstep(0.0, 0.4, back)) - 0.62 * smoothstep(0.5, 1.0, back);
	float flame = smoothstep(0.4, 0.66, left);
	vec3 fire = mix(vec3(0.6, 0.03, 0.005), vec3(1.0, 0.24, 0.02), smoothstep(0.42, 0.7, left));
	ALBEDO = mix(fire, vec3(1.0, 0.7, 0.24), smoothstep(0.74, 1.0, left));
	ALPHA = flame * fade * mix(0.5, 0.75, rim) * smoothstep(0.0, 0.25, 1.0 - rim) * smoothstep(1.0, 0.88, back);
}
