shader_type spatial;
// Rune circle on the floor, on one flat plane: an outer and an inner ring band_width apart with a
// band of glyphs between them that turns round, and a faint glow inside. Glyphs are made from
// strokes picked at random on a small grid, in the look of carved pictographs. SkillAreaFx sets
// radius, game_time, fade and the colours.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

// Colours come from the skill palette at run time; these defaults are only for the editor.
uniform vec4 ring_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
uniform vec4 glyph_color : source_color = vec4(0.54, 0.59, 0.65, 1.0);
uniform vec4 glow_color : source_color = vec4(0.36, 0.4, 0.45, 1.0);
// Radius of the outer ring, the gap to the inner ring, and the width of a ring line, in metres.
uniform float radius = 4.0;
uniform float band_width = 0.3;
uniform float line_width = 0.05;
// Glyphs round the band, and how many turns per second the band makes.
uniform float glyph_count = 48.0;
uniform float spin_speed = 0.08;
uniform float glow_alpha = 0.12;
uniform float brightness = 1.5;
uniform float game_time = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
// 1 normal, 0 when flashing is reduced: no extra brightness.
uniform float flicker = 1.0;

varying vec2 local_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 7.7) * 43758.5453);
}

// Distance to a segment.
float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// One glyph in cell space (0..1 square): strokes on a 3 x 4 grid of points, each on or off.
float glyph(vec2 uv, float id) {
	float d = 1.0;
	for (int i = 0; i < 3; i++) {
		for (int j = 0; j < 4; j++) {
			vec2 a = vec2(0.2 + float(i) * 0.3, 0.12 + float(j) * 0.25);
			if (i < 2 && hash(vec2(id, float(i * 7 + j))) > 0.55) {
				d = min(d, seg(uv, a, a + vec2(0.3, 0.0)));
			}
			if (j < 3 && hash(vec2(id + 13.0, float(i * 5 + j))) > 0.5) {
				d = min(d, seg(uv, a, a + vec2(0.0, 0.25)));
			}
		}
	}
	// Some glyphs get a ring, like an eye or a sun sign.
	if (hash(vec2(id, 99.0)) > 0.7) {
		d = min(d, abs(length(uv - vec2(0.5, 0.5)) - 0.18));
	}
	return d;
}

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float r = length(local_xz);
	float inner = radius - band_width;
	float rings = min(abs(r - radius), abs(r - inner));
	float ring = 1.0 - smoothstep(line_width * 0.5, line_width * 0.5 + 0.02, rings);
	float a = fract(atan(local_xz.y, local_xz.x) / 6.2831853 + 0.5 + game_time * spin_speed);
	float cell = floor(a * glyph_count);
	vec2 uv = vec2(fract(a * glyph_count), (r - inner) / max(band_width, 0.001));
	float in_band = step(inner + line_width, r) * step(r, radius - line_width);
	// Squash the cell so a glyph keeps its shape: the band is band_width tall and 2 pi r / count wide.
	float cell_w = 6.2831853 * (inner + band_width * 0.5) / glyph_count;
	vec2 g_uv = vec2((uv.x - 0.5) * cell_w / max(band_width, 0.001) * 0.8 + 0.5, uv.y);
	float g = glyph(g_uv, cell) * band_width;
	float glyph_line = in_band * (1.0 - smoothstep(line_width * 0.3, line_width * 0.3 + 0.015, g));
	float glow = glow_alpha * (1.0 - smoothstep(inner * 0.2, inner, r)) * step(r, inner);
	vec4 acc = vec4(glow_color.rgb * glow, glow);
	acc = mix(acc, vec4(glyph_color.rgb, 1.0), glyph_line);
	acc = mix(acc, vec4(ring_color.rgb, 1.0), ring);
	acc *= fade;
	ALBEDO = acc.rgb * mix(1.0, brightness, flicker);
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
