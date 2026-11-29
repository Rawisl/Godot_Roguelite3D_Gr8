shader_type spatial;
render_mode specular_disabled;

uniform vec4 stone_color : source_color = vec4(0.53, 0.515, 0.465, 1.0);
uniform vec4 mortar_color : source_color = vec4(0.29, 0.286, 0.262, 1.0);
uniform vec2 block_size = vec2(1.02, 0.48);

varying vec3 world_position;
varying vec3 world_normal;

float cell_hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 face = abs(normalize(world_normal));
	vec2 planar = face.x > face.z ? world_position.zy : world_position.xy;
	planar = face.y > 0.71 ? world_position.xz : planar;
	vec2 course = planar / block_size;
	course.x += mod(floor(course.y), 2.0) * 0.5;

	vec2 cell = floor(course);
	vec2 edge = 0.5 - abs(fract(course) - 0.5);
	float joint_distance = min(edge.x * 1.45, edge.y);
	float block = smoothstep(0.027, 0.067, joint_distance);
	float tooled_edge = 1.0 - smoothstep(0.045, 0.13, joint_distance);
	float grain = cell_hash(floor(planar * 18.0));
	float block_tone = 0.84 + cell_hash(cell) * 0.25;

	vec3 ashlar = stone_color.rgb * (block_tone + grain * 0.035 - tooled_edge * 0.09);
	ALBEDO = mix(mortar_color.rgb, ashlar, block);
	ROUGHNESS = 1.0;
}
