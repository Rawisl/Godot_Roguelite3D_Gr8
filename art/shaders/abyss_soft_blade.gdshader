shader_type spatial;
// The cut of an abyssal blade as fire dragged through the air (AbyssBlade in a soft look, on AbyssShapes.slash()/spear()):
// three thin sheets one inside the other. Only its edge is bright and hard; behind it flame streams back along the stroke,
// thins to smoke and is torn open. UV.x along, UV.y 0 on the edge to 1 inside, UV2.x which sheet.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// How much noise there is along it and across it, and how fast it streams back.
uniform vec2 strands = vec2(0.55, 0.42);
uniform float stream = 0.7;
uniform float body : hint_range(0.0, 1.0) = 0.7;
uniform float edge_width : hint_range(0.01, 0.4) = 0.07;
// How much of the stroke behind the edge stays while it runs.
uniform float tail : hint_range(0.1, 2.0) = 1.1;
uniform float waver = 0.0;
// Set by the script.
uniform float side = 1.0;
uniform float share = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float clock = 0.0;

void vertex() {
	VERTEX.xz *= 1.0 + waver * 0.12 * sin(UV.x * 23.0 - clock * 17.0);
	// What is left of it drifts apart: its sheets rise off each other.
	VERTEX.y += (UV2.x - 0.33) * (1.0 - fade) * 0.9;
}

void fragment() {
	float done = side > 0.0 ? UV.x : 1.0 - UV.x;
	float behind = share * 1.04 - done;
	if (behind < 0.0) {
		discard;
	}
	float sheet = UV2.x;
	float cooled = clamp(behind / tail, 0.0, 1.0);
	float drift = clock * stream + seed + sheet * 5.1;
	vec2 at = vec2(done * strands.x + drift * 0.6, UV.y * strands.y + seed * 0.37 + sheet * 0.41);
	float rolled = billow(at * 1.3);
	float strand = wisp(vec2(at.x, at.y * 2.1 + rolled * 0.1)) * 0.6 + billow(vec2(at.x * 1.6, at.y * 5.0)) * 0.4;
	// Thin at both ends, and thinner the farther in.
	float girth = pow(max(sin(3.14159 * clamp(done * 0.94 + 0.03, 0.0, 1.0)), 0.0), 0.5);
	float flame = girth * pow(max(1.0 - UV.y, 0.0), 1.15) * 1.25 + (strand - 0.6) * 0.95 * smoothstep(0.0, 0.25, UV.y);
	flame -= cooled * 0.45 + (1.0 - fade) * 1.25 + sheet * 0.12;
	float edge = exp(-UV.y / edge_width) * girth * (1.0 - cooled * 0.8) * (1.0 - smoothstep(0.0, 0.7, 1.0 - fade)) * (1.0 - sheet * 0.6);
	float head = (1.0 - smoothstep(0.0, 0.12, behind)) * (1.0 - UV.y) * step(share, 0.999) * girth;
	float heat = clamp(flame * 0.85 + edge * 0.7 + head * 0.6, 0.0, 1.0);
	float seen = clamp(smoothstep(0.02, 0.42, flame) + edge + head, 0.0, 1.0);
	// Its head is torn too, not cut off.
	seen *= smoothstep(0.0, 0.07, behind - (strand - 0.4) * 0.08 * UV.y);
	ALBEDO = burning(heat, ink_color.rgb, glow_color.rgb, core_color.rgb) * seen;
	ALPHA = seen * body * mix(1.0, 0.5, smoothstep(0.5, 1.0, heat));
}
