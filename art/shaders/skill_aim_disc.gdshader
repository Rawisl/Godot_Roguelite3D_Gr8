shader_type spatial;
// Round area of an aimed skill on the ground (a square PlaneMesh): the colour is strongest at the
// rim and fades to clear toward the middle, under a turning ornament of thin lines: an inner ring,
// a band of ticks, broken arcs, and four arrowheads pointing in from the rim.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Set by SkillAimMarker on its own material copy; radius in metres.
uniform vec4 aim_color : source_color = vec4(0.0, 0.898, 1.0, 1.0);
uniform float radius = 4.0;

// Fill alpha at the rim and at the middle; a higher falloff keeps the colour closer to the rim.
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.6;
uniform float center_alpha : hint_range(0.0, 1.0) = 0.03;
uniform float falloff : hint_range(0.5, 6.0) = 2.2;

// Ornament: alpha, line width in metres, turns per second (the arcs turn the other way).
uniform float line_alpha : hint_range(0.0, 1.0) = 0.85;
uniform float line_width = 0.05;
uniform float spin = 0.03;
// Where each part sits, as a share of the radius.
uniform float inner_ring : hint_range(0.0, 1.0) = 0.88;
uniform float arc_ring : hint_range(0.0, 1.0) = 0.6;
uniform float tick_count = 48.0;
uniform float arrow_size : hint_range(0.0, 0.5) = 0.2;

float stroke(float distance_m, float width, float soft) {
	return 1.0 - smoothstep(width * 0.5, width * 0.5 + soft, abs(distance_m));
}

vec2 turned(vec2 p, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * radius;
	float r = length(p);
	float share = r / radius;
	float soft = max(fwidth(r), 0.0001);
	float inside = 1.0 - smoothstep(radius - soft, radius, r);
	float fill = mix(center_alpha, rim_alpha, pow(clamp(share, 0.0, 1.0), falloff));

	float turn = TIME * spin * TAU;
	vec2 q = turned(p, turn);
	float lines = stroke(r - inner_ring * radius, line_width, soft);

	// Short ticks between the inner ring and the rim.
	float step_angle = TAU / tick_count;
	float tick_angle = (fract(atan(q.y, q.x) / step_angle) - 0.5) * step_angle;
	float tick_band = step(inner_ring, share) * step(share, mix(inner_ring, 1.0, 0.55));
	lines = max(lines, stroke(tick_angle * r, line_width * 0.8, soft) * tick_band * 0.7);

	// Four broken arcs, closed by a small gap each, turning the other way.
	vec2 b = turned(p, -turn * 1.5 + PI * 0.25);
	float quarter = abs(fract(atan(b.y, b.x) / (TAU * 0.25)) - 0.5) * 2.0;
	float arc = 1.0 - smoothstep(0.62, 0.62 + soft / max(r, 0.01), quarter);
	lines = max(lines, stroke(r - arc_ring * radius, line_width, soft) * arc * 0.8);

	// Arrowheads: fold the disc onto one quarter, then a chevron pointing to the middle.
	vec2 f = abs(q.x) > abs(q.y) ? vec2(abs(q.x), abs(q.y)) : vec2(abs(q.y), abs(q.x));
	float size = arrow_size * radius;
	float tip = f.x - (inner_ring * radius - size) - f.y * 1.4;
	float in_arrow = step(0.0, tip) * step(share, inner_ring);
	lines = max(lines, stroke(tip, line_width * 1.6, soft) * step(share, inner_ring));
	fill = max(fill, in_arrow * 0.4);

	ALBEDO = aim_color.rgb;
	ALPHA = max(fill, lines * line_alpha) * aim_color.a * inside;
}
