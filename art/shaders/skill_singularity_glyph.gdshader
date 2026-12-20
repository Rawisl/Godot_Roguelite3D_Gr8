shader_type spatial;
// One floating rune of the Arcane Singularity, on a small square quad: a glyph picked from strokes on a
// small grid inside a thin frame, over a faint glow. A multimesh draws many; each instance's custom data
// holds x: which glyph, y: how bright it is (it fades as the rune is swallowed). Adds light.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 glyph_color : source_color = vec4(0.95, 0.65, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.45, 0.12, 0.95, 1.0);
uniform float line_width = 0.07;
uniform float brightness = 0.9;
uniform float fade = 1.0;

varying float v_id;
varying float v_a;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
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
	if (hash(vec2(id, 99.0)) > 0.7) {
		d = min(d, abs(length(uv - vec2(0.5, 0.5)) - 0.18));
	}
	return d;
}

void vertex() {
	v_id = INSTANCE_CUSTOM.x;
	v_a = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec2 uv = UV;
	float g = glyph(uv, floor(v_id));
	float strokes = 1.0 - smoothstep(line_width * 0.5, line_width * 0.5 + 0.04, g);
	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float frame = 1.0 - smoothstep(line_width * 0.4, line_width * 0.4 + 0.03, abs(edge - 0.04));
	float glow = 0.25 * (1.0 - smoothstep(0.0, 0.7, length(uv - vec2(0.5)) * 1.4));
	vec3 col = glyph_color.rgb * (strokes + frame * 0.3) + glow_color.rgb * glow;
	// Capped, so a bad value in one of the factors cannot flood the screen.
	ALBEDO = clamp(col * v_a * brightness * fade, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
