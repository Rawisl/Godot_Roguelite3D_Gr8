shader_type spatial;
// A circle of blood magic on the ground (rite_ring.gd, VictimMark, DeathSeal): a rim, veins whose light runs in to the
// middle, a fill that spreads from the middle and signs that light one after another. Laid on a 1 x 1 plane scaled to
// the reach it stands for. Nothing moves by itself: the scripts move it on arena time.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.12, 0.2, 1.0);
uniform vec4 vein_color : source_color = vec4(0.85, 0.05, 0.15, 0.9);
uniform vec4 pulse_color : source_color = vec4(1.0, 0.6, 0.65, 1.0);
uniform vec4 fill_color : source_color = vec4(0.3, 0.0, 0.05, 0.3);
uniform float rim_width : hint_range(0.01, 0.5) = 0.07;
// How many there are round the circle, 0 for none.
uniform float veins = 13.0;
uniform float runes = 0.0;
uniform float vein_width : hint_range(0.005, 0.2) = 0.05;
// Set per mesh. How far the light has run, the share of the fill (0 to 1) and of the signs (0 to 1) that show.
uniform float flow = 0.0;
uniform float filled = 1.0;
uniform float lit = 0.0;
// 0 as it is, above it brighter.
uniform float glow = 0.0;
uniform float shown = 1.0;
// The plane is this much wider than the circle, so its pieces have room to fly apart as broken goes to 1.
uniform float span = 1.0;
uniform float broken = 0.0;

const float PIECES = 9.0;

float hash(float n) {
	return fract(sin(n * 91.7 + 3.1) * 4375.5);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * span;
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU + 0.5;
	float whole = 1.0;
	if (broken > 0.0) {
		float piece = floor(turn * PIECES);
		r -= broken * (0.15 + 0.4 * hash(piece));
		whole = smoothstep(broken * 0.3, broken * 0.3 + 0.08, 0.5 - abs(fract(turn * PIECES) - 0.5)) * step(0.0, r) * (1.0 - broken);
	}
	float edge = 0.96 + 0.012 * sin(turn * TAU * 7.0 + flow * 2.0) - r;
	float inside = smoothstep(0.0, 0.02, edge);
	float rim = (1.0 - smoothstep(rim_width * 0.5, rim_width, edge)) * inside;
	float vein = 0.0;
	float pulse = 0.0;
	if (veins > 0.5) {
		float bent = (turn + 0.014 * sin(r * 11.0) + 0.008 * sin(r * 23.0 + 2.0)) * veins;
		float own = hash(mod(floor(bent), veins));
		float off = abs(fract(bent) - 0.5) * r * TAU / veins;
		float width = vein_width * (0.3 + 0.7 * r);
		vein = (1.0 - smoothstep(width * 0.4, width, off)) * smoothstep(0.04, 0.2, r);
		pulse = smoothstep(0.55, 0.95, fract(r * 1.3 + flow + own)) * vein;
	}
	float rune = 0.0;
	if (runes > 0.5) {
		float at = turn * runes;
		float own = floor(at);
		vec2 cell = vec2(abs(fract(at) - 0.5) * 5.0, (r - 0.6) / 0.24);
		vec2 dot_of = floor(cell * vec2(2.0, 4.0));
		float sign_of = step(0.42, hash(dot_of.x * 7.0 + dot_of.y * 17.0 + own * 31.0));
		rune = sign_of * step(cell.x, 1.0) * step(0.0, cell.y) * step(cell.y, 1.0) * mix(0.14, 1.0, step((own + 0.5) / runes, lit));
	}
	float fill = fill_color.a * (1.0 - smoothstep(filled - 0.03, filled + 0.001, r));
	vec3 color = mix(fill_color.rgb, vein_color.rgb, vein * vein_color.a);
	color = mix(color, rim_color.rgb, max(rim, rune));
	color = mix(color, pulse_color.rgb, clamp(max(pulse, max(rim, rune) * glow * 0.6), 0.0, 1.0));
	ALBEDO = color * (1.0 + glow * 0.5);
	ALPHA = max(max(fill, vein * vein_color.a * mix(0.45, 1.0, pulse)), max(rim, rune) * rim_color.a) * inside * whole * shown;
}
