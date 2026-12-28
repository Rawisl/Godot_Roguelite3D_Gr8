shader_type spatial;
// A wing of nothing but fire. UV.x runs over the fingers, one unit from each to the next and one more to the body;
// UV.y from the wrist out past the tips.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
varying vec3 spot;
void vertex() { spot = VERTEX; }
void fragment() {
	float out_ = UV.y;
	// One fire burning upward through the whole wing, not a tongue to each finger.
	vec3 rise = spot - vec3(0.0, TIME * 3.4, 0.0);
	vec3 bent = rise + (noise(spot * 0.8 - vec3(0.0, TIME * 1.5, 0.0)) - 0.5) * 1.4;
	float n = noise(bent * vec3(1.3, 0.75, 1.3)) * 0.6 + noise(bent * vec3(3.2, 1.7, 3.2) - vec3(0.0, TIME * 2.0, 0.0)) * 0.4;
	float finger = abs(UV.x - round(UV.x));
	float bone = exp(-finger * 9.0) * smoothstep(0.95, 0.4, out_) * step(UV.x, 3.4);
	float left = n + 0.34 - 0.85 * out_ * out_ + bone * 0.16;
	float flame = smoothstep(0.36, 0.62, left);
	vec3 fire = mix(vec3(0.6, 0.03, 0.005), vec3(1.0, 0.27, 0.02), smoothstep(0.4, 0.66, left));
	ALBEDO = mix(fire, vec3(1.0, 0.75, 0.28), smoothstep(0.72, 1.05, left));
	ALPHA = flame * fade * 0.7 * smoothstep(1.0, 0.88, out_);
}
