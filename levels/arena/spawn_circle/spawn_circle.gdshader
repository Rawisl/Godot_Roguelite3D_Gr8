shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// A summoning circle lying on the ground: two rings, a band of runes and a six-pointed star,
// turning slowly. glow 0 leaves a faint dark mark on the ground, 1 is the full warning.

uniform vec4 color : source_color = vec4(0.62, 0.36, 1.0, 1.0);
// The lines turn this pale at their core while the circle is awake.
uniform vec4 hot_color : source_color = vec4(0.9, 0.78, 1.0, 1.0);
uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform float idle_strength : hint_range(0.0, 1.0) = 0.3;
uniform float spin_speed = 0.12;
// Fades the whole circle out without dimming its colour (the per-unit summon circles).
uniform float fade : hint_range(0.0, 1.0) = 1.0;

float ring(float r, float at, float width) {
	return 1.0 - smoothstep(0.0, width, abs(r - at));
}

// Distance from p to the segment a-b.
float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float turn = TIME * spin_speed * (0.4 + glow);
	float a = atan(p.y, p.x);
	float lines = ring(r, 0.95, 0.02) + ring(r, 0.88, 0.012) + ring(r, 0.62, 0.014);
	// Rune band between the outer rings: short strokes of two lengths, turning one way.
	float band = step(0.66, r) * step(r, 0.85);
	float cell = (a + turn) / TAU * 36.0;
	float id = floor(cell);
	float f = fract(cell);
	float tall = step(0.5, fract(sin(id * 12.9898) * 43758.5453));
	float stroke = (1.0 - smoothstep(0.06, 0.12, abs(f - 0.5)))
			* step(abs(r - 0.755), mix(0.035, 0.075, tall));
	lines += band * stroke;
	// Six-pointed star turning the other way.
	float c = cos(-turn * 1.5);
	float s = sin(-turn * 1.5);
	vec2 q = mat2(vec2(c, s), vec2(-s, c)) * p;
	float star = 1e3;
	for (int t = 0; t < 2; t++) {
		for (int i = 0; i < 3; i++) {
			float a0 = TAU * (float(i) / 3.0) + float(t) * TAU / 6.0;
			float a1 = a0 + TAU / 3.0;
			star = min(star, segment(q, vec2(cos(a0), sin(a0)) * 0.6, vec2(cos(a1), sin(a1)) * 0.6));
		}
	}
	lines += 1.0 - smoothstep(0.008, 0.022, star);
	// Soft light pooled in the middle while the circle is awake.
	float line = clamp(lines, 0.0, 1.0);
	float pool = (1.0 - smoothstep(0.0, 0.95, r)) * 0.3 * glow;
	float pulse = 0.85 + 0.15 * sin(TIME * 4.0);
	float strength = mix(idle_strength, 0.95 * pulse, glow);
	float alpha = max(line * strength, pool);
	alpha *= 1.0 - smoothstep(0.97, 1.0, r);
	ALBEDO = mix(color.rgb * mix(0.55, 1.0, glow), hot_color.rgb, line * glow * 0.6);
	ALPHA = clamp(alpha * fade, 0.0, 1.0);
}
