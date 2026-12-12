shader_type spatial;
render_mode specular_disabled;

// The preview uses these bounds for its return warning.
uniform vec2 center_origin = vec2(10.85, 0.0);
uniform vec2 center_radii = vec2(27.6, 12.6);
uniform vec2 north_river[9];
uniform vec2 south_river[9];
uniform float river_half_width = 2.7;

// The same courses as north_river and south_river (which arena_blockout.gd reads for the banks),
// kept here as constants: some Android browsers never receive a uniform array, and the river
// vanished there. Change both together.
const vec2 NORTH_RIVER[9] = vec2[](vec2(-21.0, -25.05), vec2(-8.05, -24.5), vec2(2.45, -25.9),
		vec2(14.45, -26.4), vec2(27.95, -24.9), vec2(41.45, -24.4), vec2(56.45, -25.2),
		vec2(74.45, -26.65), vec2(105.95, -26.8));
const vec2 SOUTH_RIVER[9] = vec2[](vec2(-21.0, 25.2), vec2(-8.05, 26.9), vec2(2.45, 26.6),
		vec2(14.45, 25.3), vec2(27.95, 26.15), vec2(41.45, 25.2), vec2(56.45, 25.9),
		vec2(74.45, 27.5), vec2(105.95, 26.3));
// Earth causeways across both rivers at this x, where the side spawn lanes come out of the woods.
uniform float crossing_x = 24.0;
uniform float crossing_half_width = 2.2;
uniform vec2 cave_origin = vec2(45.275, -0.8);
uniform vec2 cave_outward = vec2(-0.999796, 0.020197);
uniform vec4 soil : source_color = vec4(0.54, 0.40, 0.25, 1.0);
uniform vec4 silt : source_color = vec4(0.72, 0.56, 0.36, 1.0);
uniform vec4 grass : source_color = vec4(0.33, 0.49, 0.22, 1.0);
uniform vec4 shaded_grass : source_color = vec4(0.18, 0.34, 0.14, 1.0);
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

float trail_segment(vec2 point, vec2 start, vec2 end, vec2 half_widths) {
	vec2 segment = end - start;
	float along = clamp(dot(point - start, segment) / dot(segment, segment), 0.0, 1.0);
	return length(point - mix(start, end, along)) - mix(half_widths.x, half_widths.y, along);
}

float dirt_distance(vec2 point) {
	// The main lane stays narrow between the gate and the clearing in front of the cave.
	float cave_approach = smoothstep(19.0, 33.0, point.x) * (1.0 - smoothstep(38.0, 46.0, point.x));
	float gate_approach = 1.0 - smoothstep(-15.0, -5.0, point.x);
	float center = mix(0.0, cave_origin.y, smoothstep(20.0, 42.0, point.x)) + 0.37 * sin(point.x * 0.19);
	float half_width = 5.3 + 2.9 * cave_approach + 0.8 * gate_approach + 0.35 * sin(point.x * 0.34);
	float main_lane = max(abs(point.y - center) - half_width, max(-21.0 - point.x, point.x - cave_origin.x - 1.2));

	// The side approaches fan out toward the fortress and taper into the causeways.
	vec2 side = vec2(point.x, abs(point.y));
	vec2 bank = vec2(crossing_x - 0.75, 22.0);
	float crossing = trail_segment(side, vec2(crossing_x, 32.0), bank, vec2(crossing_half_width, 2.65));
	float to_river = clamp((point.x + 21.0) / (crossing_x + 21.0), 0.0, 1.0);
	float outer_edge = mix(point.y < 0.0 ? 11.1 : 12.5, 23.0, to_river);
	outer_edge += 0.55 * sin(to_river * 3.14159);
	float inner_edge = mix(3.1, 22.2, smoothstep(-1.0, crossing_x + 6.5, point.x));
	float approach = max(side.y - outer_edge, inner_edge - side.y);
	approach = max(approach, max(-21.0 - point.x, point.x - crossing_x - crossing_half_width));
	float glade = length((side - vec2(crossing_x, 33.0)) / vec2(1.22, 1.0)) - 4.0;
	float branch = min(min(crossing, glade), approach);

	// Round the inside corners where the side trails meet the main lane.
	float junction = max(1.6 - abs(main_lane - branch), 0.0) / 1.6;
	return min(main_lane, branch) - junction * junction * 0.4;
}

vec3 fortress_ground(vec2 point, float patches, float grit) {
	vec3 yard = mix(vec3(0.25, 0.28, 0.18), vec3(0.4, 0.345, 0.27), patches);
	float main_street = 1.0 - smoothstep(1.65, 2.2, abs(point.y + 0.15));
	float side_street = 1.0 - smoothstep(1.02, 1.62, min(abs(point.x + 34.2), abs(point.x + 52.5)));
	float cross_street = 1.0 - smoothstep(0.87, 1.4, min(abs(abs(point.y) - 15.0), abs(abs(point.y) - 29.0)));
	float plaza_radius = length(point - vec2(-35.4, -0.15));
	float plaza = 1.0 - smoothstep(9.25, 9.45, plaza_radius);
	float roads = max(max(main_street, side_street), cross_street);
	roads *= smoothstep(-77.15, -75.9, point.x);
	float paving = max(plaza, roads);

	vec2 grid = point / vec2(0.72, 0.44);
	grid.x += mod(floor(grid.y), 2.0) * 0.5;
	vec2 joint_distance = 0.5 - abs(fract(grid) - 0.5);
	float block = smoothstep(0.025, 0.118, min(joint_distance.x, joint_distance.y));
	float block_tone = hash_cell(floor(grid));
	vec3 stone = mix(vec3(0.35, 0.32, 0.28), vec3(0.53, 0.48, 0.38), block_tone);
	vec3 mortar = vec3(0.25, 0.23, 0.20);
	vec3 street = mix(mortar, stone, block) * (0.88 + 0.2 * grit);
	// A stone border marks the round plaza, with openings at the streets.
	float plaza_border = smoothstep(8.56, 8.74, plaza_radius) * plaza * (1.0 - roads);
	street *= 1.0 - 0.18 * plaza_border;
	// This lot reaches the four surrounding streets. The paving above cuts out the plaza.
	vec2 market_edge = abs(point - vec2(-43.35, -7.575)) - vec2(9.15, 7.425);
	float market = 1.0 - smoothstep(-0.12, 0.12, max(market_edge.x, market_edge.y));
	vec3 market_dirt = mix(soil.rgb, silt.rgb, 0.38 + 0.39 * patches + 0.12 * grit);
	return mix(mix(yard, market_dirt, market), street, paving);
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
	float edge_noise = (patches - 0.5) * 0.9 + (grit - 0.5) * 0.34;
	float dirt = 1.0 - smoothstep(-0.38, 0.78, dirt_distance(point) + edge_noise);
	float cave_x = point.x - cave_origin.x;

	float elevation = value_noise(point * 0.085);
	vec3 turf = mix(shaded_grass.rgb, grass.rgb, patches * 0.61 + grit * 0.19 + elevation * 0.2);
	turf *= 0.82 + elevation * 0.29;
	float outside_groves = smoothstep(29.0, 35.5, abs(point.y) + (patches - 0.5) * 2.8);
	outside_groves *= smoothstep(-20.7, -14.0, point.x);
	vec3 leaf_litter = mix(vec3(0.18, 0.23, 0.16), vec3(0.32, 0.29, 0.19), patches * 0.78 + grit * 0.22);
	turf = mix(turf, leaf_litter, outside_groves * (0.5 + (1.0 - elevation) * 0.35));
	float woods = smoothstep(-0.225, 17.475, cave_x + (patches - 0.5) * 6.5);
	woods *= 1.0 - smoothstep(22.8, 32.1, abs(point.y));
	turf = mix(turf, forest_floor.rgb * (0.74 + patches * 0.39), woods);
	vec3 earth = mix(soil.rgb, silt.rgb, patches * 0.8 + grit * 0.2);
	vec3 ground = mix(turf, earth, dirt);

	float quarter = 1.0 - smoothstep(-21.55, -19.65, point.x);
	quarter *= smoothstep(-83.0, -74.8, point.x) * (1.0 - smoothstep(44.0, 55.0, abs(point.y)));
	if (quarter > 0.0) {
		ground = mix(ground, fortress_ground(point, patches, grit), quarter);
	}

	if (point.x > NORTH_RIVER[0].x && abs(point.y) > 18.0 && abs(point.y) < 34.0) {
		float channel_center = point.y < 0.0 ? river_center(point.x, NORTH_RIVER) : river_center(point.x, SOUTH_RIVER);
		vec4 river = river_surface(point, channel_center, grit);
		float river_fade = river.a * smoothstep(NORTH_RIVER[0].x, NORTH_RIVER[0].x + 0.9, point.x);
		float causeway_dx = point.x - crossing_x + (value_noise(vec2(point.y * 0.55, 7.0)) - 0.5) * 0.45;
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
