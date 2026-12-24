shader_type spatial;
// Runes and lines a demon draws on the ground (demon_mark.gd). Measured from the middle to the edge of its plane, so
// one shader does a ritual circle, a ward, a lock on a target and the lines of a pull; the materials choose.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script.
uniform float share = 1.0;
uniform float clock = 0.0;
uniform float fade = 1.0;
uniform float flare = 0.0;
uniform float calm = 1.0;
// Opacity of the lines, and of the ground inside them.
uniform float strength : hint_range(0.0, 1.0) = 0.8;
uniform float fill : hint_range(0.0, 1.0) = 0.06;
// The two rings: their width and how strong they are.
uniform float rim_width = 0.03;
uniform float rim : hint_range(0.0, 1.0) = 1.0;
// Runes round the edge: how many (0 for none), how deep the band is, turns a second they crawl.
uniform float runes = 12.0;
uniform float rune_band = 0.16;
uniform float crawl = 0.0;
// 1: all runes lit. 0: lit one after the other with the time, clockwise from -Z, or both ways round.
uniform float steady : hint_range(0.0, 1.0) = 0.0;
uniform float both_ways : hint_range(0.0, 1.0) = 0.0;
// Share of its time it takes to open to full size.
uniform float grow : hint_range(0.0, 1.0) = 0.0;
// Corners of the figures that close in from the edge to the middle, 0 for none.
uniform float corners = 0.0;
// Streaks drawn into the middle, and streaks that run along +Z.
uniform float inward : hint_range(0.0, 1.0) = 0.0;
uniform float drag : hint_range(0.0, 1.0) = 0.0;
uniform float lanes = 7.0;
// Flash in the middle that is gone at the end, and a dark spot that grows until then.
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float shade : hint_range(0.0, 1.0) = 0.0;
// Radians a second the light breathes.
uniform float beat = 2.5;

const float TURN = 6.2831853;

float hash(float n) {
	return fract(sin(n * 91.7) * 437.5);
}

float line(float gap, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(gap));
}

// A rune of a few strokes in a unit cell.
float glyph(vec2 f, float id) {
	float inside = step(0.18, f.x) * step(f.x, 0.82) * step(0.1, f.y) * step(f.y, 0.9);
	float strokes = line(f.x - mix(0.35, 0.65, hash(id)), 0.12);
	strokes = max(strokes, line(f.y - 0.25, 0.14) * step(0.35, hash(id + 3.0)));
	strokes = max(strokes, line(f.y - 0.72, 0.14) * step(0.45, hash(id + 5.0)));
	strokes = max(strokes, line(f.x - f.y, 0.14) * step(0.5, hash(id + 8.0)));
	return strokes * inside;
}

// The outline of a regular figure whose sides are inner from the middle.
float figure(vec2 p, float turned, float inner) {
	float part = TURN / corners;
	float a = mod(atan(p.x, p.y) + turned, part) - part * 0.5;
	return line(length(p) * cos(a) - inner, rim_width);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (grow > 0.0) {
		p /= mix(0.3, 1.0, smoothstep(0.0, grow, share));
	}
	float r = length(p);
	float within = 1.0 - smoothstep(0.98, 1.0, r);
	float turn = fract(atan(p.x, -p.y) / TURN);

	float rings = line(r - 0.95, rim_width) + line(r - 0.95 + rune_band + rim_width, rim_width * 0.7) * step(0.5, runes);
	float marks = 0.0;
	float lit = 1.0;
	if (runes > 0.5) {
		float cell = (turn + clock * crawl) * runes;
		float id = mod(floor(cell), runes);
		marks = glyph(vec2(fract(cell), (r - 0.95 + rune_band) / rune_band), id);
		float place = (id + 0.5) / runes;
		place = both_ways > 0.5 ? 1.0 - abs(place * 2.0 - 1.0) : place;
		lit = max(steady, step(place, share * 1.05));
	}
	float shapes = 0.0;
	if (corners > 0.5) {
		for (int i = 0; i < 2; i++) {
			float way = fract(clock * 0.35 + float(i) * 0.5);
			shapes = max(shapes, figure(p, clock * (i == 0 ? 0.3 : -0.3), 0.72 * (1.0 - way)) * sin(way * 3.14159));
		}
		shapes *= step(r, 0.95 - rune_band);
	}
	float streaks = 0.0;
	if (inward > 0.0) {
		float cell = turn * 13.0;
		float thin = line(fract(cell) - 0.5, 0.3);
		float head = fract(r * 0.9 + clock * 0.7 + hash(floor(cell)));
		streaks = thin * smoothstep(0.55, 0.95, head) * smoothstep(0.08, 0.25, r) * step(r, 0.92) * inward;
	}
	if (drag > 0.0) {
		float cell = (p.x * 0.5 + 0.5) * lanes;
		float thin = line(fract(cell) - 0.5, 0.36);
		float behind = fract(clock * 1.4 - p.y * 0.6 + hash(floor(cell) + 2.0));
		streaks = max(streaks, thin * (1.0 - smoothstep(0.0, 0.45, behind)) * smoothstep(1.0, 0.6, r) * drag);
	}

	float breath = 0.8 + 0.2 * sin(clock * beat);
	float left = 1.0 - share;
	float burst = (1.0 - smoothstep(0.0, 0.9, r)) * left * left * flash * calm;
	float dark = (1.0 - smoothstep(0.4, 1.0, r / mix(0.15, 0.55, share))) * shade;

	float bright = clamp(max(rings * rim, max(marks * lit, max(shapes, streaks))), 0.0, 1.0);
	float dim = marks * (1.0 - lit) * 0.45;
	vec3 color = mix(ink_color.rgb, glow_color.rgb, clamp(bright + fill * 4.0, 0.0, 1.0));
	float alpha = max(max(bright * strength * breath, dim * strength), fill * (1.0 + flare * 2.0));
	color = mix(color, core_color.rgb, clamp(marks * lit * 0.55 + bright * flare * 0.7, 0.0, 1.0));
	alpha = max(alpha, bright * flare);
	color = mix(color, ink_color.rgb, dark * (1.0 - bright));
	alpha = max(alpha, dark);
	color = mix(color, core_color.rgb, clamp(burst, 0.0, 1.0));
	alpha = max(alpha, clamp(burst, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 1.0) * within * fade;
}
