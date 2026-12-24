shader_type spatial;
// A circle of blood magic on the ground (rite_ring.gd, VictimMark, DeathSeal). Blood runs round it and draws its two rims,
// signs are written between them one after another, veins carry light to the middle. Laid on a 1 x 1 plane scaled to the
// reach it stands for. Nothing moves by itself: the scripts move it on arena time.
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
// How deep the band of signs is, as a share of the reach.
uniform float rune_band : hint_range(0.05, 0.5) = 0.2;
// Set per mesh. How far the light has run, the share of the fill (0 to 1) and of the signs (0 to 1) that show.
uniform float flow = 0.0;
uniform float filled = 1.0;
uniform float lit = 0.0;
// How much of the rims has been drawn, 0 to 1.
uniform float drawn = 1.0;
// 0 as it is, above it brighter.
uniform float glow = 0.0;
uniform float shown = 1.0;
// 1 with every knock of the heart, down to 0.
uniform float beat = 0.0;
// Everything on it is drawn out toward the middle as this goes to 1.
uniform float pulled = 0.0;
// The plane is this much wider than the circle, so its pieces have room to fly apart as broken goes to 1.
uniform float span = 1.0;
uniform float broken = 0.0;

#include "res://art/shaders/blood_wet.gdshaderinc"
// Turns of the flow over the circle: how coarse the blood it is written in looks.
uniform float grain = 0.8;

const float PIECES = 9.0;

float hash(float n) {
	return fract(sin(n * 91.7 + 3.1) * 4375.5);
}

float stroke(vec2 q, vec2 a, vec2 b) {
	vec2 way = b - a;
	return length(q - a - way * clamp(dot(q - a, way) / dot(way, way), 0.0, 1.0));
}

// Three strokes from post to post of a small frame, and a dot.
float written(vec2 q, float own) {
	float left_x = -0.55;
	float line = stroke(q, vec2(left_x + 0.55 * step(0.5, hash(own + 0.3)), -0.9), vec2(left_x + 0.55 * step(0.5, hash(own + 0.7)), 0.9));
	line = min(line, stroke(q, vec2(-0.6, hash(own + 1.1) * 1.4 - 0.7), vec2(0.65, hash(own + 1.9) * 1.6 - 0.8)));
	line = min(line, stroke(q, vec2(0.6, hash(own + 2.3) * 1.2 - 0.9), vec2(0.1, hash(own + 2.9) * 1.6 - 0.6)));
	return min(line, length(q - vec2(0.55, 0.65 - hash(own + 3.7) * 1.3)) - 0.06);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * span;
	vec4 blood = flowing(p * grain, vec2(flow * 0.04, -flow * 0.03));
	float r = length(p);
	// Nothing is drawn with a ruler: the lines lean with the liquid they are made of.
	r += (blood.z - 0.5) * 0.035;
	r = mix(r, pow(max(r, 0.0001), 1.0 / (1.0 + pulled * 2.5)), step(0.001, pulled));
	float turn = atan(p.y, p.x) / TAU + 0.5;
	float whole = 1.0;
	if (broken > 0.0) {
		float piece = floor(turn * PIECES);
		r -= broken * (0.15 + 0.4 * hash(piece));
		whole = smoothstep(broken * 0.3, broken * 0.3 + 0.08, 0.5 - abs(fract(turn * PIECES) - 0.5)) * step(0.0, r) * (1.0 - broken);
	}
	float edge = 0.96 + 0.012 * sin(turn * TAU * 7.0 + flow * 2.0) - r;
	float inside = smoothstep(0.0, 0.02, edge);
	// The rim is a stream: thick and thin places run round it, and a bright head draws it.
	float ran = fract(turn + 0.08);
	float there = step(ran, drawn + 0.001);
	float head = there * (1.0 - smoothstep(0.0, 0.07, drawn - ran)) * step(drawn, 0.995);
	float stream = 0.75 + 0.35 * sin(turn * TAU * 5.0 - flow * 6.0) * sin(turn * TAU * 3.0 + flow * 2.0);
	stream *= 0.45 + blood.z * 1.1;
	float rim = (1.0 - smoothstep(rim_width * 0.35 * stream, rim_width * stream, edge)) * inside * there;
	float second = 0.0;
	float vein = 0.0;
	float pulse = 0.0;
	if (veins > 0.5) {
		float bent = (turn + 0.014 * sin(r * 11.0) + 0.008 * sin(r * 23.0 + 2.0)) * veins;
		float own = hash(mod(floor(bent), veins));
		float off = abs(fract(bent) - 0.5) * r * TAU / veins;
		float width = vein_width * (0.3 + 0.7 * r) * (1.0 + beat * 0.6);
		vein = (1.0 - smoothstep(width * 0.4, width, off)) * smoothstep(0.04, 0.2, r) * smoothstep(1.0 - drawn * 1.1, 1.0 - drawn * 1.1 + 0.1, r);
		pulse = smoothstep(0.55, 0.95, fract(r * 1.3 + flow + own)) * vein;
	}
	float rune = 0.0;
	if (runes > 0.5) {
		float at = turn * runes;
		float own = floor(at);
		float middle = 0.96 - rim_width - rune_band * 0.62;
		vec2 q = vec2((fract(at) - 0.5) * TAU * middle / runes, r - middle) / (rune_band * 0.42);
		float line = written(q, own * 7.0 + 1.0);
		float alight = step((own + 0.5) / runes, lit);
		line += (0.5 - blood.z) * 0.22;
		rune = (1.0 - smoothstep(0.08, 0.24, line)) * step(abs(q.x), 1.0) * step(abs(q.y), 1.05) * mix(0.16, 1.0, alight);
		second = (1.0 - smoothstep(0.004, 0.012, abs(r - (0.96 - rim_width - rune_band * 1.25)))) * there;
	}
	float fill = fill_color.a * (0.35 + blood.z * 1.0 + blood.w * 0.5) * (1.0 - smoothstep(filled - 0.03, filled + 0.001, r)) * (1.0 + beat * 0.5);
	vec3 color = mix(fill_color.rgb, vein_color.rgb, vein * vein_color.a);
	float lines = max(max(rim, second), rune);
	color = mix(color, rim_color.rgb, lines);
	color = mix(color, pulse_color.rgb, clamp(max(pulse, lines * (head + glow * 0.6 + beat * 0.35)), 0.0, 1.0));
	// Wet, raised where it is thick.
	vec3 n = normalize((VIEW_MATRIX * vec4(blood.x * 1.1, 1.0, blood.y * 1.1, 0.0)).xyz);
	vec3 lit_color = wet(color, color * 0.3, pulse_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	ALBEDO = mix(lit_color, color, 0.35) * (1.0 + glow * 0.5);
	ALPHA = clamp(max(max(fill, vein * vein_color.a * mix(0.45, 1.0, pulse)), lines * rim_color.a), 0.0, 1.0) * inside * whole * shown;
}
