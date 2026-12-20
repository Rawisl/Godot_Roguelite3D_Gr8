shader_type spatial;
// Magic circle on the ground under the dome of the survival challenge: three rings, a band of runes
// turning between the two outer ones, a hexagram turning the other way inside and a small ring in the
// middle. Everything is measured against the radius, so it looks the same at any size. The mesh is a
// plane twice the radius wide.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Palette `survival_arrival`; the challenge sets it from its config.
uniform vec4 color : source_color = vec4(0.55, 0.9, 1.0, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float spin = 0.0;
uniform int rune_count = 40;
uniform float line_width = 0.006;
uniform float fill_alpha = 0.06;

const float TAU_F = 6.2831853;

float ring(float r, float at, float w) {
	return 1.0 - smoothstep(w, w * 2.0, abs(r - at));
}

float segment(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return 1.0 - smoothstep(w, w * 2.0, length(pa - ba * h));
}

float triangle(vec2 p, float radius, float turn, float w) {
	float shape = 0.0;
	for (int i = 0; i < 3; i++) {
		float a0 = turn + float(i) * TAU_F / 3.0;
		float a1 = turn + float(i + 1) * TAU_F / 3.0;
		shape += segment(p, vec2(cos(a0), sin(a0)) * radius, vec2(cos(a1), sin(a1)) * radius, w);
	}
	return shape;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float w = line_width;
	float rings = ring(r, 0.985, w * 1.6) + ring(r, 0.925, w) + ring(r, 0.6, w) + ring(r, 0.58, w * 0.7) + ring(r, 0.16, w);
	// Runes between the two outer rings, turning slowly.
	float slot = TAU_F / float(rune_count);
	float sa = mod(a + spin, slot) - slot * 0.5;
	float mid = 0.955;
	vec2 q = vec2(sa * mid, r - mid);
	float diamond = (1.0 - smoothstep(0.011, 0.016, abs(q.x) + abs(q.y))) * smoothstep(0.004, 0.009, abs(q.x) + abs(q.y));
	float tick = (1.0 - smoothstep(w, w * 2.0, abs(abs(q.x) - slot * mid * 0.38))) * step(abs(q.y), 0.02);
	// Hexagram: two triangles turning against each other.
	float star = triangle(p, 0.6, -spin * 0.6, w * 1.2) + triangle(p, 0.6, -spin * 0.6 + TAU_F / 6.0, w * 1.2);
	// Short spokes from the small ring to the star.
	float spokes = (1.0 - smoothstep(w, w * 2.0, abs(sin((a - spin * 0.6) * 6.0) * r))) * step(0.16, r) * step(r, 0.58) * 0.35;
	float fill = (1.0 - smoothstep(0.9, 0.985, r)) * fill_alpha;
	float shape = clamp(rings + diamond + tick * 0.8 + star + spokes + fill, 0.0, 1.0) * step(r, 1.0);
	ALBEDO = color.rgb * 1.6;
	ALPHA = shape * fade * color.a;
}
