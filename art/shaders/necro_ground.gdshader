shader_type spatial;
// The Necromancer's flat decals, drawn on a square plane: the edge of the plane's inner circle is
// the edge of the spell, so a decal as big as its hit area never reads bigger than it is. Hard cel
// edges, three purples. One program for every style, so there is one thing to compile.
// Also worn upright by the meteor portals and flat in the sky by the revive portal.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

// 0 rune circle, 1 swirling hole, 2 shock band, 3 impact scorch, 4 pulling whirl.
uniform int style = 0;
uniform vec4 color_light : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform vec4 color_mid : source_color = vec4(0.55, 0.28, 0.95, 1.0);
uniform vec4 color_ink : source_color = vec4(0.08, 0.02, 0.14, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
// Rune circle: how far round it is drawn. Scorch: how far it has spread.
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float spin = 1.0;
// Shock band: inner edge as a share of the radius (the outer edge is at band_outer).
uniform float band_inner : hint_range(0.0, 1.0) = 0.8;
uniform float band_outer : hint_range(0.0, 1.0) = 1.0;

const float TAU_F = 6.28318530718;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Value noise that wraps around after `period` steps in x, for angles.
float ring_noise(float x, float period, float seed) {
	float i = floor(x);
	float f = fract(x);
	float a = hash(vec2(mod(i, period), seed));
	float b = hash(vec2(mod(i + 1.0, period), seed));
	return mix(a, b, f * f * (3.0 - 2.0 * f));
}

float fill(float edge, float d, float soft) {
	return 1.0 - smoothstep(edge - soft, edge + soft, d);
}

float ring_line(float r, float at, float half_width, float soft) {
	return fill(half_width, abs(r - at), soft);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

vec2 rotated(vec2 p, float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float soft = clamp(fwidth(r), 0.002, 0.03);
	float turn = atan(p.y, p.x) / TAU_F + 0.5;
	float t = TIME * spin;
	vec3 color = color_mid.rgb;
	float alpha = 0.0;

	if (style == 0) {
		vec2 q = rotated(p, t * 0.5);
		float star = 1.0;
		for (int i = 0; i < 5; i++) {
			float a0 = TAU_F * float(i) / 5.0;
			float a1 = TAU_F * float(i + 2) / 5.0;
			star = min(star, segment(q, vec2(cos(a0), sin(a0)) * 0.66, vec2(cos(a1), sin(a1)) * 0.66));
		}
		float glyph = fract(turn * 16.0 - t * 0.12);
		float cell = floor(mod(turn * 16.0 - t * 0.12, 16.0));
		float runes = step(0.18, glyph) * step(glyph, 0.82)
				* step(0.5, hash(vec2(cell, floor((r - 0.72) / 0.055)))) * step(0.73, r) * step(r, 0.87);
		float lines = max(ring_line(r, 0.93, 0.035, soft), ring_line(r, 0.69, 0.018, soft));
		lines = max(lines, fill(0.022, star, soft));
		lines = max(lines, runes);
		lines = max(lines, ring_line(r, 0.2, 0.02, soft));
		float ink = max(ring_line(r, 0.985, 0.015, soft), ring_line(r, 0.875, 0.012, soft));
		float drawn = step(fract(turn + 0.25), progress + 0.001);
		color = mix(color_mid.rgb, color_light.rgb, step(0.9, r) + fill(0.022, star, soft));
		alpha = max(lines, fill(0.95, r, soft) * 0.14);
		color = mix(color, color_ink.rgb, ink);
		alpha = max(alpha, ink * 0.8) * drawn;
	} else if (style == 1) {
		// The arms wind inward; the edge is ragged so it does not read as a flat plate.
		float ragged = ring_noise(turn * 18.0 + t * 1.5, 18.0, 3.0) * 0.07;
		float arms = sin(turn * TAU_F * 3.0 + r * 11.0 + t * 5.0)
				+ 0.5 * sin(turn * TAU_F * 5.0 - r * 7.0 + t * 3.0);
		float depth = smoothstep(0.12, 0.6, r);
		color = color_ink.rgb;
		color = mix(color, color_mid.rgb * 0.6, step(0.25, arms) * depth);
		color = mix(color, color_mid.rgb, step(0.9, arms) * depth);
		float rim = step(0.8 - ragged, r);
		color = mix(color, color_mid.rgb, rim);
		color = mix(color, color_light.rgb, step(0.86 - ragged, r) * step(r, 0.93 - ragged));
		color = mix(color, color_ink.rgb, step(0.95 - ragged * 0.6, r));
		alpha = fill(1.0 - ragged * 0.5, r, soft) * 0.96;
	} else if (style == 2) {
		float ragged = (ring_noise(turn * 36.0 - t * 3.0, 36.0, 7.0) - 0.5) * (band_outer - band_inner) * 0.7;
		float inside = fill(band_outer, r, soft) * (1.0 - fill(band_inner + ragged, r, soft));
		float k = clamp((r - band_inner) / max(band_outer - band_inner, 0.001), 0.0, 1.0);
		color = mix(color_mid.rgb * 0.7, color_mid.rgb, step(0.35, k));
		color = mix(color, color_light.rgb, step(0.68, k));
		color = mix(color, color_ink.rgb, step(0.9, k));
		alpha = inside * mix(0.5, 0.95, k);
	} else if (style == 3) {
		float spikes = ring_noise(turn * 14.0, 14.0, 11.0) * 0.3 + ring_noise(turn * 34.0, 34.0, 5.0) * 0.12;
		float reach = progress * (0.62 + spikes);
		float crack = step(0.82, ring_noise(turn * 24.0, 24.0, 23.0)) * step(r, progress * 0.98);
		float body = fill(reach, r, soft);
		color = color_ink.rgb;
		color = mix(color, color_mid.rgb, ring_line(r, reach * 0.82, 0.05, soft));
		color = mix(color, color_light.rgb, fill(reach * 0.3, r, soft) * (1.0 - progress * 0.6));
		alpha = max(body * 0.72, crack * 0.6);
		alpha = max(alpha, ring_line(r, 0.97, 0.025, soft) * step(progress, 0.999) * 0.8);
	} else {
		// Streaks spiralling into the middle: it shows which way the pull goes.
		float flow = fract(r * 2.5 + t * 1.6 + turn * 3.0);
		float lane = fract(turn * 14.0 + r * 3.5);
		float streak = step(0.55, flow) * step(lane, 0.22) * smoothstep(0.1, 0.35, r);
		float rim = ring_line(r, 0.965, 0.022, soft);
		color = mix(color_mid.rgb, color_light.rgb, step(0.82, flow));
		color = mix(color, color_light.rgb, rim);
		alpha = max(streak * 0.7, rim * 0.9);
		alpha = max(alpha, fill(0.99, r, soft) * 0.1);
	}

	ALBEDO = color;
	ALPHA = clamp(alpha * fade, 0.0, 1.0);
}
