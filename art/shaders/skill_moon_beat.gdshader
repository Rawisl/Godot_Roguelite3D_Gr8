shader_type spatial;
// The ground of Moon Beat: one flat quad whose centre is the caster. It draws the bright ring that closes, the
// dim target line it closes on, and the three pips that show how each beat went, so the whole cue costs one
// transparent layer. Every size is in metres from the middle; half_size is half the quad's width in metres. The
// outer edges of the ring and of the target line are at `ring` and `target`, so the effect can put them exactly
// where the logic has them. `counting` is 1 while a press counts: the target line is then thick. `pips` holds
// the result of each beat: 0 waiting, 1 on the beat, 2 missed. game_time comes from the effect, so it holds on
// Pause. Inside the closing ring runes and streaks of moonlight turn clockwise (`spin`, radians). A beat on the
// beat flashes the target line and sends a small ripple off it (`flash`, 0 to 1, -1 none); a beat not taken lets
// the ring run on past the line and fade (`ghost`, its radius, and `ghost_alpha`). `pip_flash` lights the three
// pips together at the end.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(0.78, 0.7, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 line_color : source_color = vec4(0.72, 0.75, 0.86, 1.0);
uniform vec4 pending_color : source_color = vec4(0.6, 0.63, 0.75, 1.0);
uniform vec4 hit_color : source_color = vec4(0.95, 0.92, 1.0, 1.0);
uniform vec4 miss_color : source_color = vec4(0.34, 0.3, 0.5, 1.0);
uniform float half_size = 4.5;
uniform float ring = 4.0;
// Width of the bright ring and of the glow it drags behind it, in metres, measured inwards from `ring`.
uniform float ring_band = 0.14;
uniform float ring_glow = 0.6;
uniform float ring_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float target = 1.0;
// Width of the target line: thin at rest, thick while a press counts, measured inwards from `target`.
uniform float line_band = 0.06;
uniform float line_band_thick = 0.22;
// How bright the target line is against the ring (below 1), at rest and while a press counts.
uniform float line_strength : hint_range(0.0, 1.0) = 0.38;
uniform float line_strength_thick : hint_range(0.0, 1.0) = 0.7;
uniform float counting : hint_range(0.0, 1.0) = 0.0;
uniform float spin = 0.0;
uniform float flash = -1.0;
uniform float ghost = 1.0;
uniform float ghost_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float pip_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 pips = vec3(0.0);
// Where the pips sit: their distance from the middle, the angle between two of them and their radius, in metres
// and radians. The middle pip is on the +Z side, the side facing the camera.
uniform float pip_distance = 1.7;
uniform float pip_spread = 0.5;
uniform float pip_radius = 0.16;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
// 1 lets the light shimmer, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

// Puts a colour of opacity a_over on top of one of opacity a_under; xyz is the colour, w the opacity.
vec4 over(vec4 under, vec4 top) {
	float a = top.w + under.w * (1.0 - top.w);
	vec3 c = (top.rgb * top.w + under.rgb * under.w * (1.0 - top.w)) / max(a, 0.0001);
	return vec4(c, a);
}

// A band whose outer edge is at `edge` and which reaches `width` inwards.
float band(float r, float edge, float width) {
	float soft = 0.02;
	return smoothstep(edge - width - soft, edge - width, r) * (1.0 - smoothstep(edge - soft, edge, r));
}

vec4 pip_colour(float state) {
	if (state > 1.5) {
		return miss_color;
	}
	if (state > 0.5) {
		return hit_color;
	}
	return pending_color;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * half_size;
	float r = length(p);
	vec4 col = vec4(0.0);
	// The target line: dim, and thick while a press counts.
	float width = mix(line_band, line_band_thick, counting);
	float strength = mix(line_strength, line_strength_thick, counting);
	// A dark edge under it keeps it readable on pale ground.
	col = over(col, vec4(0.05, 0.04, 0.1, band(r, target + 0.05, width + 0.1) * strength * 0.7));
	col = over(col, vec4(line_color.rgb, band(r, target, width) * strength));
	// The second thin line while a press counts, so the moment reads without sound.
	col = over(col, vec4(core_color.rgb, band(r, target + 0.17, 0.035) * counting));
	if (flash >= 0.0 && flash < 1.0) {
		float left = 1.0 - flash;
		col = over(col, vec4(core_color.rgb, band(r, target + 0.04, 0.26) * left * left * mix(0.5, 1.0, flicker)));
		col = over(col, vec4(line_color.rgb, band(r, target + 0.9 * flash, 0.05) * left));
	}
	col = over(col, vec4(ring_color.rgb, band(r, ghost, ring_band * 0.7) * ghost_alpha));
	// Runes and streaks of moonlight inside the ring, turning clockwise.
	float a = atan(p.y, p.x + 0.00001) - spin;
	float inner = ring - ring_band - 0.12;
	float cell = fract(a / TAU * 16.0);
	float slot = floor(a / TAU * 16.0);
	float across = (r - (inner - 0.16)) / 0.16;
	float glyph = step(abs(across), 1.0) * step(0.2, cell) * step(cell, 0.65)
			* max(step(abs(across - 0.6 * sin(mod(slot, 16.0) * 2.4)), 0.22), step(abs(cell - 0.42), 0.05));
	float streak = smoothstep(0.55, 1.0, sin(a * 3.0 + r * 2.5)) * smoothstep(inner - 1.0, inner - 0.3, r)
			* step(r, inner - 0.34);
	float inside = step(target + 0.3, r) * ring_alpha;
	col = over(col, vec4(ring_color.rgb, (glyph * 0.55 + streak * 0.14) * inside));
	// The ring: bright, with a glow dragged behind it and a white core.
	float shimmer = 1.0 + 0.1 * sin(game_time * 20.0) * flicker;
	float glow = (1.0 - smoothstep(0.0, ring_glow, ring - r)) * step(r, ring - ring_band) * 0.28;
	col = over(col, vec4(ring_color.rgb, glow * ring_alpha));
	float line = band(r, ring, ring_band);
	col = over(col, vec4(ring_color.rgb, line * ring_alpha));
	float core = band(r, ring - ring_band * 0.2, ring_band * 0.5);
	col = over(col, vec4(core_color.rgb * shimmer, core * ring_alpha));
	// The three pips, one per beat, left to right as seen from the camera.
	for (int i = 0; i < 3; i++) {
		float angle = (float(i) - 1.0) * pip_spread;
		vec2 centre = vec2(sin(angle), cos(angle)) * pip_distance;
		float d = length(p - centre);
		float state = pips[i];
		vec4 pc = pip_colour(state);
		float disc = 1.0 - smoothstep(pip_radius - 0.03, pip_radius, d);
		float halo = (1.0 - smoothstep(pip_radius, pip_radius * 2.4, d)) * step(0.5, state) * step(state, 1.5) * 0.35;
		col = over(col, vec4(pc.rgb, halo));
		col = over(col, vec4(pc.rgb, disc * pc.a));
		float burst = (1.0 - smoothstep(pip_radius, pip_radius * 3.0, d)) * pip_flash;
		col = over(col, vec4(core_color.rgb, burst * mix(0.5, 1.0, flicker)));
	}
	ALBEDO = col.rgb;
	ALPHA = col.w * fade;
}
