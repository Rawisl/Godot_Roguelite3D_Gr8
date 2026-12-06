shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Ground circle for the scroll trip: an outer and an inner ring about 0.3 m apart with small
// runes between them, turning slowly. The mesh is a plane twice the outer radius wide.

uniform vec4 color : source_color = vec4(0.35, 0.85, 1.0, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float outer_radius = 1.0;
uniform float ring_gap = 0.3;
uniform float line_width = 0.035;
uniform float spin = 0.0;
uniform int rune_count = 12;

float line(float d, float w) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.02, abs(d));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * outer_radius;
	float r = length(p);
	float a = atan(p.y, p.x) + spin;
	float inner = outer_radius - ring_gap;
	float rings = line(r - (outer_radius - line_width), line_width) + line(r - inner, line_width * 0.8);
	// Runes: a small diamond in each slot between the rings, with a tick on each side.
	float slot = 6.2831853 / float(rune_count);
	float sa = mod(a, slot) - slot * 0.5;
	float mid = (inner + outer_radius - line_width) * 0.5;
	vec2 q = vec2(sa * mid, r - mid);
	float diamond = 1.0 - smoothstep(0.045, 0.065, abs(q.x) + abs(q.y));
	float hollow = smoothstep(0.015, 0.03, abs(q.x) + abs(q.y));
	float tick = line(abs(q.x) - slot * mid * 0.35, 0.02) * step(abs(q.y), ring_gap * 0.25);
	float runes = diamond * hollow + tick * 0.7;
	// A faint fill inside the inner ring.
	float fill = (1.0 - smoothstep(inner - 0.1, inner, r)) * 0.12;
	float shape = clamp(rings + runes + fill, 0.0, 1.0) * step(r, outer_radius);
	ALBEDO = color.rgb * 1.6;
	ALPHA = shape * fade * color.a;
}
