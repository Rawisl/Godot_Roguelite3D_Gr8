shader_type spatial;
// Path of a skill sent straight ahead, on a flat PlaneMesh whose -Z end is the far one: bright
// sides fading toward the middle line, a pointed head at the far end, faint chevrons running
// toward it, and a tail that fades in from the commander's feet.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Set by SkillAimMarker on its own material copy; half width and full length in metres.
uniform vec4 aim_color : source_color = vec4(0.0, 0.898, 1.0, 1.0);
uniform float half_width = 1.5;
uniform float lane_length = 6.0;

// Fill alpha at the sides and on the middle line; a higher falloff keeps it closer to the sides.
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.6;
uniform float center_alpha : hint_range(0.0, 1.0) = 0.08;
uniform float falloff : hint_range(0.5, 6.0) = 2.2;

uniform float line_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float line_width = 0.1;
// How far the sides fall back from the tip, as a share of the half width.
uniform float head_slope : hint_range(0.0, 2.0) = 0.7;
// Chevrons: metres apart, alpha, metres per second.
uniform float chevron_gap = 1.3;
uniform float chevron_alpha : hint_range(0.0, 1.0) = 0.4;
uniform float chevron_speed = 1.2;
// Share of the length over which the tail fades in.
uniform float tail_fade : hint_range(0.0, 1.0) = 0.3;

float stroke(float distance_m, float width, float soft) {
	return 1.0 - smoothstep(width * 0.5, width * 0.5 + soft, abs(distance_m));
}

void fragment() {
	float side = abs(UV.x * 2.0 - 1.0) * half_width;
	float ahead = (1.0 - UV.y) * lane_length;
	// Metres behind the pointed front; lines of the same value are chevrons.
	float behind = lane_length - ahead - side * head_slope;
	float soft = max(fwidth(behind), 0.0001);
	float soft_side = max(fwidth(side), 0.0001);
	float inside = smoothstep(0.0, soft, behind);

	float from_rim = min(half_width - side, behind);
	float fill = mix(center_alpha, rim_alpha, pow(clamp(1.0 - from_rim / half_width, 0.0, 1.0), falloff));

	float lines = stroke(half_width - side - line_width * 0.5, line_width, soft_side);
	lines = max(lines, stroke(behind - line_width, line_width * 2.0, soft));
	float along = (fract((behind + TIME * chevron_speed) / chevron_gap) - 0.5) * chevron_gap;
	float chevron = stroke(along, line_width * 1.5, soft) * (1.0 - side / half_width * 0.6);

	float tail = smoothstep(0.0, max(tail_fade, 0.001), ahead / lane_length);
	ALBEDO = aim_color.rgb;
	ALPHA = max(max(fill, lines * line_alpha), chevron * chevron_alpha) * aim_color.a * inside * tail;
}
