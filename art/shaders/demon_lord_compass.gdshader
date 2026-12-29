shader_type spatial;
// The ring under the Demon Lord that tells where to stand. A thin circle; on each side whose plate has cracked a quarter
// of it stands out as a thick band of signs, with a line inside that runs out with the time left, and a spear of ember
// light that points in at him. Laid on a flat square; +Z of the mesh is ahead of him. The body and
// the rock before it hide it.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 ring_color : source_color = vec4(0.25, 0.62, 1.0, 0.8);
uniform vec4 band_color : source_color = vec4(0.06, 0.2, 0.55, 0.72);
uniform vec4 sign_color : source_color = vec4(0.62, 0.9, 1.0, 1.0);
uniform vec4 spear_color : source_color = vec4(1.0, 0.45, 0.16, 1.0);
uniform vec4 spear_core : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform vec4 lost_color : source_color = vec4(0.3, 0.36, 0.45, 0.4);
// Metres from the middle to the edge of the square, and to the circle.
uniform float extent = 6.0;
uniform float radius = 4.5;
uniform float line_width = 0.07;
uniform float band_width = 0.8;
// Half of what a side takes of the circle, in radians.
uniform float half_arc = 0.82;
// Per side (front, right, back, left): the share of its time left, 0 when it is shut; 1 when its plate is gone.
uniform vec4 open = vec4(0.0);
uniform vec4 lost = vec4(0.0);
// 1 while the commander stands on the open side.
uniform float ready = 0.0;
uniform float clock = 0.0;

float line(float d, float w) {
	float soft = fwidth(d) + 0.008;
	return 1.0 - smoothstep(w, w + soft, abs(d));
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// One of a few signs, in a cell from -1 to 1.
float glyph(vec2 p, float kind) {
	float d = segment(p, vec2(0.0, -0.75), vec2(0.0, 0.75));
	if (kind < 0.25) {
		d = min(d, segment(p, vec2(0.0, 0.7), vec2(0.55, 0.1)));
		d = min(d, segment(p, vec2(0.0, -0.1), vec2(-0.55, -0.6)));
	} else if (kind < 0.5) {
		d = min(d, abs(length(p - vec2(0.0, 0.2)) - 0.42));
	} else if (kind < 0.75) {
		d = min(segment(p, vec2(-0.45, -0.7), vec2(-0.45, 0.7)), segment(p, vec2(-0.45, 0.6), vec2(0.5, 0.0)));
		d = min(d, segment(p, vec2(0.5, 0.0), vec2(-0.45, -0.3)));
	} else {
		d = min(d, segment(p, vec2(-0.5, 0.3), vec2(0.5, 0.65)));
		d = min(d, segment(p, vec2(-0.5, -0.5), vec2(0.5, -0.15)));
	}
	return d;
}

void add(inout vec4 under, vec4 over, float share) {
	float a = clamp(over.a * share, 0.0, 1.0);
	float whole = a + under.a * (1.0 - a);
	under.rgb = whole > 0.001 ? (over.rgb * a + under.rgb * under.a * (1.0 - a)) / whole : over.rgb;
	under.a = whole;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * extent;
	float r = length(p);
	// Clockwise from ahead of him, seen from above.
	float round_at = atan(-p.x, p.y);
	vec4 c = vec4(0.0);
	float dim = 1.0;
	for (int side = 0; side < 4; side++) {
		float off = round_at - float(side) * 1.5707963;
		off = off - 6.2831853 * floor(off / 6.2831853 + 0.5);
		if (lost[side] > 0.5 && abs(off) < 0.7) {
			dim = 0.0;
		}
	}
	float thin = max(line(r - radius, line_width), 0.5 * line(r - radius + 0.2, line_width * 0.35));
	add(c, mix(lost_color, ring_color, dim), thin);
	for (int side = 0; side < 4; side++) {
		float left = open[side];
		if (left <= 0.0) {
			continue;
		}
		float off = round_at - float(side) * 1.5707963;
		off = off - 6.2831853 * floor(off / 6.2831853 + 0.5);
		float beat = 0.86 + 0.14 * sin(clock * 6.0);
		float bright = mix(beat, 1.25, ready) * mix(0.6, 1.0, smoothstep(0.0, 0.35, left));
		// Metres along the circle to the end of the side, and across the band from its middle.
		float ends = (half_arc - abs(off)) * r;
		float across = r - (radius + band_width * 0.5 - 0.1);
		float soft = 0.03;
		float in_band = smoothstep(0.0, soft, ends) * (1.0 - smoothstep(band_width * 0.5, band_width * 0.5 + soft, abs(across)));
		add(c, vec4(band_color.rgb * bright, band_color.a), in_band);
		float edge = max(line(abs(across) - band_width * 0.5, 0.045) * smoothstep(-soft, soft, ends),
				line(ends, 0.045) * (1.0 - smoothstep(band_width * 0.5, band_width * 0.5 + soft, abs(across))));
		add(c, vec4(ring_color.rgb * bright, 1.0), edge);
		// The signs, none where the spear is.
		float cells = 9.0;
		float along = (off / half_arc * 0.5 + 0.5) * cells;
		float cell = floor(along);
		float cell_long = 2.0 * half_arc * radius / cells;
		vec2 q = vec2((fract(along) - 0.5) * cell_long, across) / (band_width * 0.42);
		float kind = fract(sin((cell + float(side) * 11.0) * 78.23) * 437.5);
		float sign_line = 1.0 - smoothstep(0.1, 0.2, glyph(q, kind));
		add(c, vec4(sign_color.rgb * bright, sign_color.a), sign_line * in_band * step(0.62, abs(off) * radius));
		// The time that is left.
		float runs = line(r - radius + 0.42, 0.05) * smoothstep(0.0, 0.02, half_arc * left - abs(off));
		add(c, vec4(sign_color.rgb, 0.95), runs);
		// The spear, and a flame to either side of it.
		vec2 s = vec2(off * r, r - (radius + 0.15));
		float thrust = 0.12 * sin(clock * 5.0);
		s.y += thrust;
		float body = abs(s.x) / 0.34 + (s.y < 0.0 ? -s.y / 1.15 : s.y / 0.62);
		vec2 w = vec2(abs(s.x) - 0.42, s.y - 0.3);
		float wing = abs(w.x * 0.8 + w.y * 0.6) / 0.16 + abs(w.y * 0.8 - w.x * 0.6) / 0.62;
		float halo = exp(-dot(s, s) * 1.1) * 0.6;
		add(c, vec4(spear_color.rgb, spear_color.a), halo * bright);
		add(c, spear_color, 1.0 - smoothstep(0.9, 1.05, min(body, wing)));
		add(c, spear_core, 1.0 - smoothstep(0.35, 0.6, body));
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
