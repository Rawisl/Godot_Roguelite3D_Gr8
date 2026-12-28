shader_type canvas_item;
render_mode unshaded, blend_mix;

#include "res://art/shaders/hazard_realm_outline.gdshaderinc"
#include "res://art/shaders/hazard_realm_light.gdshaderinc"

uniform sampler2D arena_frame : filter_linear, repeat_disable;
uniform vec3 ray_origin;
uniform vec3 origin_right;
uniform vec3 origin_down;
uniform vec3 ray_direction;
uniform vec3 direction_right;
uniform vec3 direction_down;
uniform vec3 base_offset;
uniform float expansion_progress = 0.0;
uniform float descent_progress = 0.0;
uniform float wall_height = 0.8;
uniform vec3 entry_shade = vec3(0.48, 0.37, 0.66);
uniform vec3 entry_glow = vec3(0.56, 0.26, 0.97);
uniform vec3 entry_core = vec3(0.82, 1.0, 0.97);

float island_scale(float drop) {
	return mix(1.0, 0.45 / rim_radius, pow(drop, 1.3));
}

float swept_circle(vec2 ground, vec2 falling_ground, vec2 center, float radius, float drop, float scale) {
	vec2 from_center = ground - center;
	vec2 path = falling_ground - center * scale - from_center;
	float along = clamp(-dot(from_center, path) / max(dot(path, path), 0.0001), 0.0, 1.0);
	return length(mix(ground, falling_ground, along) - center * island_scale(drop * along))
			- radius * island_scale(drop * along);
}

float raised_circle(vec2 ground, vec2 shift, vec2 center, float radius) {
	vec2 from_center = ground - center;
	float along = clamp(-dot(from_center, shift) / max(dot(shift, shift), 0.0001), 0.0, 1.0);
	return length(from_center + along * shift) - radius;
}

void fragment() {
	vec3 origin = ray_origin + UV.x * origin_right + UV.y * origin_down;
	vec3 direction = ray_direction + UV.x * direction_right + UV.y * direction_down;
	float distance_to_plane = -origin.y / min(-0.0001, direction.y);
	vec2 ground = origin.xz + direction.xz * distance_to_plane;
	float hit = step(direction.y, -0.0001) * step(0.0, distance_to_plane);
	float drop = smoothstep(0.0, 1.0, descent_progress);
	// Sample the plane at the falling outline, including the shelves along the taper.
	vec2 falling_ground = ground + (direction.xz * base_offset.y / min(-0.0001, direction.y)
			- base_offset.xz) * drop;
	float scale = island_scale(drop);
	float opening = mix(0.35 / rim_radius, 1.0, smoothstep(0.035, 1.0, expansion_progress));
	float pad_extension = smoothstep(0.32, 0.97, expansion_progress);
	float angle = atan(falling_ground.y, falling_ground.x);
	float motion = expansion_progress + descent_progress;
	float ripples = sin(angle * 23.0 + motion * 20.0) * sin(angle * 11.0 - motion * 13.0);
	float edge = island_edge(falling_ground, scale * opening, pad_extension)
			+ ripples * 0.19 * sin(motion * PI);
	float feather = max(fwidth(edge), 0.12);
	float uncovered = edge;
	float top_edge = island_edge(ground, 1.0, 1.0);
	if (descent_progress > 0.0) {
		// The floor and each pad stay revealed behind their respective parts of the outline.
		float swept_edge = swept_circle(ground, falling_ground, vec2(0.0), rim_radius, drop, scale);
		for (int i = 0; i < 5; i++) {
			vec3 pad = pad_circles[i];
			swept_edge = min(swept_edge, swept_circle(ground, falling_ground, pad.xy, pad.z, drop, scale));
		}
		uncovered = min(edge, min(top_edge, swept_edge));
	}
	if (expansion_progress > 0.80) {
		// Project the volume from the floor to the parapet top so the black layer
		// never cuts across the raised wall as the outline drops away.
		float wall_reveal = smoothstep(0.80, 1.0, expansion_progress);
		vec2 wall_shift = direction.xz * wall_height * wall_reveal / min(-0.0001, direction.y);
		float wall_edge = raised_circle(ground, wall_shift, vec2(0.0), rim_radius * opening);
		for (int i = 0; i < 5; i++) {
			vec3 pad = pad_circles[i];
			wall_edge = min(wall_edge, raised_circle(ground, wall_shift,
					pad.xy * opening * pad_extension, pad.z * opening));
		}
		uncovered = min(uncovered, wall_edge - feather * wall_reveal);
	}
	float outside = mix(1.0, smoothstep(-feather, feather, uncovered), hit);
	float front = mix(1.0, smoothstep(-0.65, 0.18, top_edge), smoothstep(0.015, 0.22, descent_progress));
	float glow_fade = hit * front * (1.0 - smoothstep(0.83, 1.0, descent_progress));

	vec3 arena = texture(arena_frame, UV).rgb;
	float darkness = smoothstep(0.0, 1.0, expansion_progress);
	float luminance = dot(arena, vec3(0.299, 0.587, 0.114));
	vec3 shade = mix(arena, luminance * entry_shade, darkness * 0.72) * (1.0 - darkness);
	float halo = exp(-abs(edge) * 2.15) * glow_fade;
	float core = (1.0 - smoothstep(0.035, feather + 0.11, abs(edge))) * glow_fade;
	float fragments = smoothstep(0.40, 0.94, sin(angle * 51.0 + motion * 24.0)) *
			exp(-abs(edge - 0.52) * 6.0) * glow_fade;
	float glow = clamp(halo * 0.67 + core + fragments * 0.48, 0.0, 1.0);
	vec3 light = mix(entry_glow, entry_core, core);

	float lit = hazard_light_amount(hazard_light_edge(UV));
	COLOR = vec4(mix(shade, light, glow), max(outside * (1.0 - lit), glow));
}
