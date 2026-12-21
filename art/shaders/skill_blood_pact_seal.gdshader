shader_type spatial;
// The seal Blood Pact draws on the ground in its wind-up: a flat quad whose centre is the caster. The outer
// ring sits at `edge`, a share of half the quad's width, so the effect can put it exactly on the burst
// radius at the start and close it in on the feet. Inside it are concentric rings, two bands of runes turning
// against each other and the lines of a six pointed figure; threads of gold run from the rim to the middle and
// spark there, the middle stays darker than the rim until it lights, and as `closing` (0 at the start, 1 when
// shut) grows gold cracks split the ground out from the middle. `fade` dims the whole seal. game_time comes
// from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 dark_color : source_color = vec4(0.14, 0.08, 0.02, 1.0);
uniform vec4 bronze_color : source_color = vec4(0.55, 0.33, 0.1, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.72, 0.2, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.74, 1.0);
uniform float edge : hint_range(0.0, 1.0) = 0.9;
// Width of the outer ring, as a share of half the quad's width.
uniform float band : hint_range(0.0, 0.2) = 0.018;
uniform float closing : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.38;
uniform int rune_count = 18;
uniform float game_time = 0.0;
// 1 lets the core pulse, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float line_at(float r, float at, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(r - at));
}

// A band of runes between two radii: one mark a cell, shaped by its number.
float rune_band(float a, float rr, float from, float to, float count) {
	float cell = fract(a / TAU * count);
	float id = mod(floor(a / TAU * count), count);
	float v = (rr - from) / (to - from);
	if (v < 0.0 || v > 1.0) {
		return 0.0;
	}
	float stem = step(abs(cell - 0.3 - 0.2 * hash(id)), 0.06);
	float bar = step(abs(v - 0.2 - 0.6 * hash(id + 7.0)), 0.09) * step(0.2, cell) * step(cell, 0.75);
	float dot_mark = step(length(vec2(cell - 0.7, (v - 0.5) * 0.6)), 0.09) * step(0.5, hash(id + 3.0));
	return clamp(stem + bar + dot_mark, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float rr = r / max(edge, 0.001);
	float a = atan(p.y, p.x + 0.00001);
	float inside = 1.0 - smoothstep(edge - 0.004, edge, r);
	float outer = smoothstep(edge - band - 0.004, edge - band, r) * inside;
	float rings = line_at(rr, 0.9, 0.012) + line_at(rr, 0.68, 0.016) + line_at(rr, 0.5, 0.01) + line_at(rr, 0.2, 0.012);
	float runes = rune_band(a + game_time * 0.7, rr, 0.72, 0.87, float(rune_count))
			+ rune_band(a - game_time * 0.9, rr, 0.53, 0.65, float(rune_count) * 0.67);
	// Two triangles: a six pointed figure between the middle rings.
	float figure = 0.0;
	for (int k = 0; k < 6; k++) {
		float at = float(k) / 6.0 * TAU + game_time * 0.25;
		float along = dot(p / max(edge, 0.001), vec2(cos(at), sin(at)));
		figure = max(figure, line_at(along, 0.25, 0.012) * step(rr, 0.5));
	}
	// Threads running in from the rim, and a spark in the middle as each arrives.
	float spoke_id = floor(a / TAU * 12.0);
	float spoke = 1.0 - smoothstep(0.02, 0.07, abs(fract(a / TAU * 12.0 + 0.08 * sin(rr * 14.0 + spoke_id)) - 0.5));
	float travel = fract(rr + game_time * 1.8 + hash(spoke_id));
	float threads = spoke * pow(travel, 6.0) * step(rr, 0.95);
	float arrive = (1.0 - smoothstep(0.0, 0.16, rr)) * pow(fract(game_time * 1.8 + 0.3), 8.0) * flicker;
	// Cracks splitting the ground out from the middle as the seal presses on it.
	float crack_id = floor((a + PI) / TAU * 9.0);
	float wander = 0.22 * sin(rr * 17.0 + crack_id * 2.0) + 0.1 * sin(rr * 43.0 + crack_id);
	float ray = 1.0 - smoothstep(0.004, 0.016, abs(fract((a + PI) / TAU * 9.0) - 0.5 - wander * 0.6) * rr);
	float cracks = ray * step(rr, closing * (0.55 + 0.4 * hash(crack_id))) * closing;

	float pulse = 0.85 + 0.15 * sin(game_time * 14.0) * flicker;
	float core = (1.0 - smoothstep(0.0, 0.45, rr)) * closing * closing * pulse;
	float marks = clamp(rings + runes + figure, 0.0, 1.0);
	vec3 colour = mix(dark_color.rgb, bronze_color.rgb, smoothstep(0.1, 1.0, rr));
	colour = mix(colour, mix(bronze_color.rgb, rim_color.rgb, 0.7), marks);
	colour = mix(colour, rim_color.rgb, clamp(outer, 0.0, 1.0));
	colour = mix(colour, core_color.rgb, clamp(core + threads + arrive + cracks, 0.0, 1.0));
	float alpha = fill_alpha * (0.55 + 0.45 * (1.0 - rr));
	alpha = max(alpha, clamp(outer + marks * 0.9 + threads + arrive + cracks + core, 0.0, 1.0));
	ALBEDO = colour;
	ALPHA = alpha * inside * fade;
}
