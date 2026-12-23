// The floor splitting with light under a boss that gathers itself, and the ring of it at the burst.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0);
// How far the splits have run out, 0 to 1 of the plane's half width.
uniform float reach = 0.0;
// Radius of the running ring, 0 to 1; none below zero.
uniform float wave = -1.0;
uniform float strength = 1.0;

float hash(float n) {
	return fract(sin(n * 91.7) * 43758.5453);
}

// Bends an angle's coordinate by the radius, so a split zigzags.
float jag(float r, float seed) {
	float x = r * 9.0;
	return mix(hash(floor(x) + seed), hash(floor(x) + 1.0 + seed), fract(x)) - 0.5;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU + 0.5;
	float glow = 0.0;
	// Long splits, then shorter ones between them.
	for (int layer = 0; layer < 2; layer++) {
		float count = layer == 0 ? 9.0 : 17.0;
		float far = layer == 0 ? 1.0 : 0.62;
		float seed = float(layer) * 13.0;
		float at = turn * count + jag(r, seed + floor(turn * count)) * 0.55;
		float away = abs(fract(at) - 0.5) / count * TAU * r;
		// Wrapped, so the split astride the angle's seam (-X) is as long on both sides of it.
		float ends = reach * far * (0.6 + 0.4 * hash(mod(floor(at), count) + seed));
		float width = 0.022 * (1.0 - r / max(ends, 0.001)) + 0.004;
		float inside = step(r, ends);
		glow += inside * (smoothstep(width, width * 0.25, away) + 0.3 * smoothstep(width * 5.0, 0.0, away));
	}
	float heart = smoothstep(0.34 * reach + 0.02, 0.0, r) * 0.5;
	float ring = 0.0;
	if (wave >= 0.0) {
		ring = smoothstep(0.09, 0.0, abs(r - wave)) * (1.0 - wave);
	}
	float light = (min(glow, 1.4) + heart) * strength + ring * 2.2;
	ALBEDO = mix(tint, vec3(1.0), clamp(light - 0.9, 0.0, 0.8));
	ALPHA = clamp(light, 0.0, 1.0) * smoothstep(1.0, 0.85, r);
}
