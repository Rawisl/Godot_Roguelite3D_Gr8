shader_type spatial;
// The fire of its wings laid close over its body.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
varying vec3 spot;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	VERTEX += NORMAL * 0.05 / length(MODEL_MATRIX[0].xyz);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 rise = spot - vec3(0.0, TIME * 2.6, 0.0);
	vec3 bent = rise + (noise(spot * 1.4 - vec3(0.0, TIME * 1.5, 0.0)) - 0.5) * 1.2;
	float n = noise(bent * vec3(2.2, 1.3, 2.2)) * 0.6 + noise(bent * vec3(5.0, 2.8, 5.0)) * 0.4;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float left = n + 0.12 + rim * 0.4;
	vec3 fire = mix(vec3(0.6, 0.03, 0.005), vec3(1.0, 0.27, 0.02), smoothstep(0.35, 0.66, left));
	ALBEDO = mix(fire, vec3(1.0, 0.75, 0.28), smoothstep(0.72, 1.05, left));
	ALPHA = mix(0.45, 0.95, smoothstep(0.3, 0.62, left)) * fade;
}
