shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Tongues of flame standing on the floor, for a ring or a thread: brightest at the foot.
uniform vec3 foot : source_color = vec3(1.0, 0.75, 0.2);
uniform vec3 tip : source_color = vec3(0.9, 0.12, 0.02);
uniform float fade = 1.0;
uniform float tongues = 26.0;
// How far down UV.y the foot of the flames is: a quad 1, the side of a CylinderMesh 0.5.
uniform float foot_v = 1.0;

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
	float up = 1.0 - UV.y / foot_v;
	float n = noise(vec2(UV.x * tongues, up * 3.0 - TIME * 4.0));
	n += 0.5 * noise(vec2(UV.x * tongues * 2.3, up * 6.0 - TIME * 7.0));
	float flame = smoothstep(up * 1.25, up * 1.25 + 0.35, n * 0.85);
	ALBEDO = mix(foot, tip, clamp(up * 1.3, 0.0, 1.0));
	ALPHA = fade * max(flame, smoothstep(0.14, 0.0, up));
}
