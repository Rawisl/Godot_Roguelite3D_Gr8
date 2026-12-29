shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;

#include "res://art/shaders/hazard_realm_outline.gdshaderinc"

uniform float entry_progress = 1.0;
uniform vec3 rim_color = vec3(0.45, 0.21, 0.95);
uniform vec3 rim_hot = vec3(0.69, 0.99, 1.0);
varying vec2 island_point;

void vertex() {
	island_point = VERTEX.xz;
}

void fragment() {
	vec2 point = island_point;
	float angle = atan(point.y, point.x);
	float travel = smoothstep(0.07, 0.84, entry_progress);
	float wave_strength = smoothstep(0.06, 0.15, entry_progress) *
			(1.0 - smoothstep(0.74, 0.96, entry_progress));
	float ripples = sin(angle * 23.0 + travel * 20.0) * sin(angle * 11.0 - travel * 13.0);
	float radius_scale = mix(0.35 / rim_radius, 1.0, travel);
	float pad_extension = smoothstep(0.32, 0.97, travel);
	float edge = island_edge(point, radius_scale, pad_extension) + ripples * 0.19 * sin(travel * PI);
	float width = max(fwidth(edge), 0.06);
	float wave = (1.0 - smoothstep(0.035, width + 0.09, abs(edge))) * wave_strength;
	float wave_glow = exp(-abs(edge) * 1.95) * wave_strength;
	float fragments = smoothstep(0.4, 0.94, sin(angle * 51.0 + travel * 24.0)) *
			exp(-abs(edge + 0.50) * 5.0) * wave_strength;

	float landed = smoothstep(0.77, 0.97, entry_progress);
	float distance_to_rim = island_edge(point, 1.0, 1.0);
	float pulse = 0.83 + 0.17 * sin(angle * 9.0 - TIME * 1.5);
	float line = exp(-abs(distance_to_rim) * 12.0);
	float glow = exp(-abs(distance_to_rim) * 2.7);
	float marks = smoothstep(0.55, 0.92, cos(angle * 72.0)) *
			exp(-abs(distance_to_rim + 0.42) * 14.0);
	ALBEDO = mix(rim_color, rim_hot,
			clamp((line + marks) * landed + wave, 0.0, 1.0));
	ALPHA = clamp((line + glow * 0.46 + marks * 0.58) * landed * pulse +
			wave + wave_glow * 0.77 + fragments * 0.56, 0.0, 1.0);
}
