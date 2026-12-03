shader_type canvas_item;
// Ornaments drawn over a card's StyleBoxFlat, in the manner of classic playing cards: an inner
// double line, corner ornaments, a grain on the paper and, for the back, a lattice with a medallion
// in the middle. Everything is mirrored on both axes, so the card reads the same upside down.
// One shader for every card kind; `kind` picks the ornaments.

// 0 enemy card, 1 boss card, 2 curse card, 3 card back.
uniform int kind = 0;
// Card size in display pixels; all lengths below are in these pixels.
uniform vec2 card_size = vec2(200.0, 280.0);
uniform vec4 line_color : source_color = vec4(0.42, 0.27, 0.15, 0.85);
uniform vec4 accent_color : source_color = vec4(0.75, 0.55, 0.25, 1.0);
// Distance of the inner double line from the card edge.
uniform float inset = 13.0;
// Width of a drawn line.
uniform float line_width = 1.2;
// Strength of the paper or wood grain.
uniform float grain = 0.06;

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

// Signed distance to a rounded box of half size b and radius r, centred on the origin.
float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Coverage of a line at distance d, with a one-pixel soft edge.
float stroke(float d, float width) {
	return clamp(width * 0.5 - abs(d) + 0.5, 0.0, 1.0);
}

float fill(float d) {
	return clamp(0.5 - d, 0.0, 1.0);
}

// A diamond (rhombus) of half sizes s, as card pips are drawn.
float diamond(vec2 p, vec2 s) {
	p = abs(p);
	return (p.x / s.x + p.y / s.y - 1.0) * min(s.x, s.y) * 0.7;
}

void fragment() {
	vec2 p = (UV - 0.5) * card_size;
	// Mirrored into one quarter: every ornament is drawn once and shows in all four corners.
	vec2 m = abs(p);
	vec2 half_size = card_size * 0.5;
	vec2 corner = half_size - vec2(inset);
	float ink = 0.0;
	float gold = 0.0;

	// Inner double line.
	ink = max(ink, stroke(box(p, corner, 8.0), line_width));
	ink = max(ink, stroke(box(p, corner - 4.0, 6.0), line_width * 0.7));

	// Corner ornament: a pip with two small dots along the lines.
	vec2 c = m - (corner - vec2(12.0));
	if (kind == 0) {
		gold = max(gold, fill(diamond(c, vec2(5.0, 7.0))));
		gold = max(gold, fill(length(c - vec2(-13.0, 0.0)) - 1.6));
		gold = max(gold, fill(length(c - vec2(0.0, -13.0)) - 1.6));
	} else if (kind == 1) {
		// Spikes: a bigger pip with three sharp points fanning out from the corner.
		gold = max(gold, fill(diamond(c, vec2(7.0, 9.0))));
		for (int i = 0; i < 3; i++) {
			float a = radians(15.0 + float(i) * 30.0);
			vec2 dir = vec2(cos(a), sin(a));
			vec2 q = c - dir * 12.0;
			vec2 local = vec2(dot(q, dir), dot(q, vec2(-dir.y, dir.x)));
			gold = max(gold, fill(diamond(local, vec2(7.0, 2.2))));
		}
		// A gem on the middle of the top and bottom edges.
		vec2 g = vec2(p.x, m.y - (half_size.y - inset));
		gold = max(gold, fill(diamond(g, vec2(9.0, 6.0))));
		ink = max(ink, stroke(diamond(g, vec2(9.0, 6.0)), line_width));
	} else if (kind == 2) {
		// Runes: a ring in each corner with short marks around it, and dashes along the sides.
		float r = length(c);
		gold = max(gold, stroke(r - 8.0, line_width));
		float marks = step(0.55, fract(atan(c.y, c.x) / 6.2832 * 8.0));
		gold = max(gold, stroke(r - 12.0, 2.2) * marks);
		gold = max(gold, fill(r - 2.5));
		float side = step(0.5, fract(p.y / 11.0)) * stroke(m.x - (corner.x - 2.0), 2.0)
				* step(m.y, corner.y - 30.0);
		gold = max(gold, side * 0.7);
	} else {
		// Back: a diamond lattice inside the inner line and a medallion in the middle.
		float inner = box(p, corner - 9.0, 4.0);
		vec2 l = vec2(p.x + p.y, p.x - p.y) / 14.0;
		float lattice = max(stroke((fract(l.x) - 0.5) * 9.9, line_width),
				stroke((fract(l.y) - 0.5) * 9.9, line_width));
		gold = max(gold, lattice * fill(inner) * 0.55);
		ink = max(ink, stroke(inner, line_width));
		float medal = length(p / vec2(1.0, 1.25));
		float plate = fill(medal - 34.0);
		gold = mix(gold, 0.0, plate);
		gold = max(gold, stroke(medal - 34.0, 2.0));
		gold = max(gold, stroke(medal - 27.0, line_width));
		gold = max(gold, fill(diamond(p, vec2(12.0, 18.0))));
		gold = max(gold, fill(diamond(m - vec2(0.0, 52.0), vec2(5.0, 7.0))));
		gold = max(gold, fill(diamond(m - vec2(40.0, 0.0), vec2(4.0, 6.0))));
	}

	// Grain: paper for the enemy and boss cards, smoke for the curse card, wood for the back.
	vec2 g = kind == 3 ? vec2(p.x * 0.08, p.y * 0.9) : p * 0.12;
	float n = noise(g) * 0.6 + noise(g * 3.1) * 0.4;
	float shade = (n - 0.5) * grain * fill(box(p, half_size - 2.0, 10.0));

	vec4 color = vec4(0.0, 0.0, 0.0, max(-shade * 4.0, 0.0));
	color = mix(color, vec4(1.0, 1.0, 1.0, max(shade * 4.0, 0.0)), step(0.0, shade));
	color = mix(color, line_color, ink * line_color.a);
	color = mix(color, accent_color, gold * accent_color.a);
	COLOR = color;
}
