shader_type spatial;
// Warning on the ground where something of the Black Dragon comes down (DragonOmen): a red rim, marks that turn round
// inside it, slowly and then fast, and for its landing cracks that fill with light. On a flat quad.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 red : source_color = vec4(1.0, 0.149, 0.243, 1.0);
uniform vec4 deep : source_color = vec4(0.35, 0.0, 0.06, 1.0);
uniform float marks = 6.0;
// 0 for none.
uniform float cracks = 0.0;
// Set by the script: 0 to 1 over the wait, how far the marks have turned, metres from its middle to its rim.
uniform float share = 0.0;
uniform float turned = 0.0;
uniform float radius = 2.0;

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Metres to the nearest edge between two cells of broken ground.
float crack_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float first = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + hash2(cell + g) - f);
			if (d < first) {
				second = first;
				first = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return second - first;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float thick = 0.09 / radius;
	float rim = 1.0 - smoothstep(thick, thick * 1.6, abs(r - 0.95));
	float a = atan(p.y, p.x) / 6.2832 + 0.5;
	float beat = 0.75 + 0.25 * sin(share * share * 60.0);
	// Slanted marks that point inward.
	float at = fract((a + turned) * marks + (0.8 - r) * 0.6);
	float mark = step(at, 0.42) * step(0.66, r) * step(r, 0.82);
	float inner = (1.0 - smoothstep(thick * 0.5, thick, abs(r - mix(0.95, 0.12, share)))) * 0.8;
	float lit = max(max(rim, mark * 0.85), inner);
	float glow = 0.0;
	if (cracks > 0.0) {
		float open = share * share;
		glow = (1.0 - smoothstep(0.03, 0.05 + 0.13 * open, crack_at(p * radius * 0.75))) * step(r, 0.95) * smoothstep(1.05 - open * 1.2, 1.0, 1.0 - r * 0.55) * open;
	}
	float strength = mix(0.55, 1.0, share) * beat;
	ALBEDO = mix(deep.rgb, red.rgb * mix(0.9, 1.25, share), max(lit, glow));
	ALPHA = step(r, 0.99) * max(max(lit, glow) * strength, 0.16 * share);
}
