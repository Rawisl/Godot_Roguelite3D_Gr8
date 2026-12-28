shader_type spatial;
// Fire turning about its own middle, for the side of a CylinderMesh.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float spin = 7.0;
uniform float fade = 1.0;
uniform vec3 deep = vec3(0.75, 0.07, 0.01);
uniform vec3 bright = vec3(1.0, 0.72, 0.22);
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	float up = 1.0 - UV.y * 2.0;
	VERTEX.xz += vec2(sin(TIME * 3.1 + up * 4.0), cos(TIME * 2.6 + up * 3.4)) * 0.35 * up;
}
void fragment() {
	float up = 1.0 - UV.y * 2.0;
	float a = UV.x * 6.28318 + TIME * spin + up * 6.0;
	float n = noise(vec3(cos(a) * 2.2, sin(a) * 2.2, up * 5.0 - TIME * 2.2));
	n = n * 0.65 + 0.35 * noise(vec3(cos(a) * 5.0, sin(a) * 5.0, up * 11.0 - TIME * 4.0));
	float flame = smoothstep(0.42, 0.72, n);
	ALBEDO = mix(deep, bright, smoothstep(0.5, 0.85, n + 0.15 * (1.0 - up)));
	ALPHA = flame * fade * smoothstep(1.0, 0.7, up) * smoothstep(0.05, 0.6, abs(dot(NORMAL, VIEW))) * 0.75;
}
