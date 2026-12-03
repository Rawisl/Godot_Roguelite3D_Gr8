shader_type spatial;
render_mode specular_disabled;

uniform vec2 center_origin = vec2(10.85, 0.0);
uniform vec2 center_radii = vec2(27.6, 12.6);
uniform vec2 north_river[9];
uniform vec2 south_river[9];
uniform float river_half_width = 2.7;
// Earth causeways across both rivers at this x, where the side spawn lanes come out of the woods.
uniform float crossing_x = 24.0;
uniform float crossing_half_width = 2.2;
uniform vec2 cave_origin = vec2(45.275, -0.8);
uniform vec2 cave_outward = vec2(-0.999796, 0.020197);
uniform vec4 soil : source_color = vec4(0.49, 0.36, 0.23, 1.0);
uniform vec4 silt : source_color = vec4(0.68, 0.53, 0.36, 1.0);
uniform vec4 moss : source_color = vec4(0.36, 0.43, 0.25, 1.0);
uniform vec4 deep_moss : source_color = vec4(0.22, 0.29, 0.19, 1.0);
uniform vec4 forest_floor : source_color = vec4(0.115, 0.17, 0.159, 1.0);

varying vec2 ground_position;

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

vec3 fortress_ground(vec2 point, float patches, float grit) {
	vec3 yard = mix(vec3(0.25, 0.28, 0.18), vec3(0.4, 0.345, 0.27), patches);
	float main_street = 1.0 - smoothstep(1.65, 2.2, abs(point.y + 0.15));
	float side_street = 1.0 - smoothstep(1.02, 1.62, min(abs(point.x + 34.2), abs(point.x + 52.5)));
	float cross_street = 1.0 - smoothstep(0.87, 1.4, min(abs(abs(point.y) - 15.0), abs(abs(point.y) - 29.0)));
	float square = 1.0 - smoothstep(0.8, 1.1, length((point + vec2(34.2, 0.15)) / vec2(4.8, 3.25)));
	float paving = max(square, max(max(main_street, side_street), cross_street));

	vec2 grid = point / vec2(0.72, 0.44);
	grid.x += mod(floor(grid.y), 2.0) * 0.5;
	vec2 joint_distance = 0.5 - abs(fract(grid) - 0.5);
	float block = smoothstep(0.025, 0.118, min(joint_distance.x, joint_distance.y));
	float block_tone = hash_cell(floor(grid));
	vec3 stone = mix(vec3(0.35, 0.32, 0.28), vec3(0.53, 0.48, 0.38), block_tone);
	vec3 mortar = vec3(0.25, 0.23, 0.20);
	vec3 street = mix(mortar, stone, block) * (0.88 + 0.2 * grit);
	return mix(yard, street, paving);
}

float river_center(float x, vec2 course[9]) {
	float center = course[0].y;
	for (int i = 0; i < 8; i++) {
		float progress = clamp((x - course[i].x) / (course[i + 1].x - course[i].x), 0.0, 1.0);
		center += progress * (course[i + 1].y - course[i].y);
	}
	return center;
}

vec4 river_surface(vec2 point, float center, float grit) {
	float across = point.y - center;
	float edge_noise = (value_noise(vec2(point.x * 0.49, center)) - 0.5) * 0.43;
	float inner_distance = river_half_width + edge_noise - abs(across);
	float water = smoothstep(-0.115, 0.16, inner_distance);
	float bank = smoothstep(-0.9, -0.12, inner_distance);
	float depth = smoothstep(0.08, 1.86, inner_distance);
	float ripples = value_noise(vec2(point.x * 0.43 - TIME * 0.64, across * 4.6));
	float flow = value_noise(vec2(point.x * 0.25 - TIME * 0.29, across * 1.36));
	float gleam = smoothstep(0.67, 0.93, ripples) * smoothstep(0.32, 0.64, flow);
	float foam = (1.0 - smoothstep(0.025, 0.16, abs(inner_distance - 0.22))) *
		smoothstep(0.2, 0.64, ripples);
	vec3 water_tint = mix(vec3(0.26, 0.48, 0.44), vec3(0.103, 0.275, 0.31), depth);
	water_tint += flow * vec3(0.045, 0.071, 0.077) + gleam * vec3(0.14, 0.19, 0.17);
	water_tint = mix(water_tint, vec3(0.63, 0.76, 0.65), foam * 0.78);
	vec3 shore = mix(vec3(0.29, 0.29, 0.21), vec3(0.48, 0.4, 0.29), grit);
	return vec4(mix(shore, water_tint, water), bank);
}

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 point = ground_position;
	float patches = value_noise(point * 0.21);
	float grit = value_noise(point * 2.4);
	float center_distance = length((point - center_origin) / center_radii);
	float clearing = 1.0 - smoothstep(0.84, 1.12, center_distance + (patches - 0.5) * 0.24);
	float lane_offset = sin((point.x + 19.9) * 0.107 - 3.184) * 1.3;
	float trail = 1.0 - smoothstep(1.3, 3.5, abs(point.y - lane_offset) + patches * 0.8);
	float cave_x = point.x - cave_origin.x;
	trail *= smoothstep(-26.0, -16.0, point.x) * (1.0 - smoothstep(-6.825, 2.175, cave_x));

	float elevation = value_noise(point * 0.085);
	vec3 turf = mix(deep_moss.rgb, moss.rgb, patches * 0.61 + grit * 0.19 + elevation * 0.2);
	turf *= 0.82 + elevation * 0.29;
	float outside_groves = smoothstep(29.0, 35.5, abs(point.y) + (patches - 0.5) * 2.8);
	outside_groves *= smoothstep(-20.7, -14.0, point.x);
	vec3 leaf_litter = mix(vec3(0.18, 0.23, 0.16), vec3(0.32, 0.29, 0.19), patches * 0.78 + grit * 0.22);
	turf = mix(turf, leaf_litter, outside_groves * (0.5 + (1.0 - elevation) * 0.35));
	float woods = smoothstep(-0.225, 17.475, cave_x + (patches - 0.5) * 6.5);
	woods *= 1.0 - smoothstep(22.8, 32.1, abs(point.y));
	turf = mix(turf, forest_floor.rgb * (0.74 + patches * 0.39), woods);
	vec3 earth = mix(soil.rgb, silt.rgb, patches * 0.8 + grit * 0.2);
	vec3 ground = mix(turf, earth, max(clearing, trail * 0.72));

	float quarter = 1.0 - smoothstep(-21.55, -19.65, point.x);
	quarter *= smoothstep(-82.0, -69.0, point.x) * (1.0 - smoothstep(44.0, 55.0, abs(point.y)));
	if (quarter > 0.0) {
		ground = mix(ground, fortress_ground(point, patches, grit), quarter);
	}

	// The causeway's track: from the meadow across the river into the clearing in the woods.
	float causeway_dx = point.x - crossing_x + (value_noise(vec2(point.y * 0.55, 7.0)) - 0.5) * 0.45;
	float track = (1.0 - smoothstep(1.2, 2.6, abs(causeway_dx) + patches * 0.6))
			* smoothstep(17.0, 21.0, abs(point.y)) * (1.0 - smoothstep(34.0, 37.0, abs(point.y)));
	ground = mix(ground, earth * 0.92, track * 0.75);
	// Clearing in the woods where the lane begins.
	float glade = 1.0 - smoothstep(3.6, 5.4, length(vec2(point.x - crossing_x, abs(point.y) - 33.0)) + patches * 1.2);
	ground = mix(ground, mix(earth, turf, 0.35), glade * 0.85);

	if (point.x > north_river[0].x && abs(point.y) > 18.0 && abs(point.y) < 34.0) {
		float channel_center = point.y < 0.0 ? river_center(point.x, north_river) : river_center(point.x, south_river);
		vec4 river = river_surface(point, channel_center, grit);
		float river_fade = river.a * smoothstep(north_river[0].x, north_river[0].x + 0.9, point.x);
		float side = abs(causeway_dx);
		float on_causeway = 1.0 - smoothstep(crossing_half_width - 0.15, crossing_half_width + 0.15, side);
		// The causeway stands a little above the water: its shadow falls on the downstream side.
		float shadow = smoothstep(crossing_half_width - 0.1, crossing_half_width + 0.1, causeway_dx)
				* (1.0 - smoothstep(crossing_half_width + 0.3, crossing_half_width + 1.8, causeway_dx));
		// And the water darkens a little where it meets the earth on either side.
		float contact = 1.0 - smoothstep(crossing_half_width, crossing_half_width + 0.7, side);
		vec3 water = river.rgb * (1.0 - 0.5 * shadow) * (1.0 - 0.18 * contact);
		ground = mix(ground, water, river_fade * (1.0 - on_causeway));
		// Packed earth on top, its sunlit edge lighter, the shaded edge darker, wet at the foot.
		float slope = smoothstep(crossing_half_width - 0.9, crossing_half_width - 0.1, side);
		vec3 top = mix(soil.rgb, silt.rgb, patches * 0.5 + grit * 0.3);
		vec3 bank = top * (causeway_dx < 0.0 ? 1.12 : 0.68);
		vec3 causeway = mix(top, bank, slope) * mix(1.0, 0.8, river.a * slope);
		ground = mix(ground, causeway, river_fade * on_causeway);
	}

	vec2 from_mouth = point - cave_origin;
	float cave_depth = dot(from_mouth, cave_outward);
	float cave_side = dot(from_mouth, vec2(cave_outward.y, -cave_outward.x));
	float cave_shadow = (1.0 - smoothstep(0.6, 3.55, cave_depth)) * smoothstep(-4.0, -2.0, cave_depth);
	cave_shadow *= 1.0 - smoothstep(1.9, 3.05, abs(cave_side));
	ground = mix(ground, forest_floor.rgb * 0.15, cave_shadow * 0.96);

	float grain = hash_cell(floor(point * 8.0));
	ALBEDO = ground * (0.97 + grain * 0.06);
	ROUGHNESS = 1.0;
}
