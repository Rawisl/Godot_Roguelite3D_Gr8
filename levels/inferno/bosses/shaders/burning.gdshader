shader_type spatial;
// Cloth alight. COLOR carries where each corner hangs at rest, and how far down the cloth it is.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float burn = 0.0;
uniform float puff = 0.0;
varying vec4 rest;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	rest = COLOR;
	VERTEX += NORMAL * (0.03 + puff * COLOR.a * (0.6 + 0.4 * sin(TIME * 13.0 + COLOR.r * 40.0)));
}
void fragment() {
	vec2 p = rest.rg * 34.0;
	float n = 0.6 * noise(vec2(p.x, p.y + TIME * 6.0)) + 0.4 * noise(vec2(p.x * 2.3, p.y * 2.0 + TIME * 11.0));
	float lit = smoothstep(1.0 - burn, 1.25 - burn, n * 0.5 + rest.a * 0.75);
	ALBEDO = mix(vec3(0.85, 0.1, 0.01), vec3(1.0, 0.75, 0.25), smoothstep(0.35, 0.75, n));
	ALPHA = lit * (0.45 + 0.55 * n) * (puff == 0.0 ? 1.0 : 0.5);
}
