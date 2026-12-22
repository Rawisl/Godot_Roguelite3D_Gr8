shader_type spatial;
render_mode unshaded, fog_disabled;

// Far below the rings: the demon realm, a slow blue storm seen through the dark.

uniform vec4 deep : source_color = vec4(0.004, 0.015, 0.028, 1.0);
uniform vec4 cloud : source_color = vec4(0.045, 0.168, 0.33, 1.0);
uniform vec4 spark : source_color = vec4(0.22, 0.514, 0.95, 1.0);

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

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float radius = length(ground_position);
	float turn = TIME * 0.035 + 7.0 / (radius + 9.0);
	vec2 swirled = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * ground_position;
	float broad = value_noise(swirled * 0.075 + vec2(TIME * 0.03, 0.0));
	float fine = value_noise(swirled * 0.23 - vec2(0.0, TIME * 0.06));
	float body = smoothstep(0.35, 0.85, broad * 0.68 + fine * 0.32);
	float filament = 1.0 - smoothstep(0.0, 0.05, abs(broad - fine * 0.9 - 0.08));
	vec3 color = mix(deep.rgb, cloud.rgb, body);
	color += spark.rgb * filament * body * 0.55;
	ALBEDO = color * (1.0 - smoothstep(30.0, 66.0, radius) * 0.85);
}
