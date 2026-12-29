shader_type spatial;
render_mode unshaded, fog_disabled;

// Slow lava: dark plates drifting over the melt, bright seams between them. Two noise lookups only:
// it covers much of the screen on the web.

uniform vec4 crust : source_color = vec4(0.09, 0.035, 0.028, 1.0);
uniform vec4 molten : source_color = vec4(0.72, 0.16, 0.02, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.62, 0.12, 1.0);
uniform float scale = 0.16;
// Distance from the middle of the map at which it starts sinking into the dark.
uniform float fade_from = 30.0;
uniform float fade_to = 80.0;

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
	vec2 point = ground_position * scale;
	float broad = value_noise(point + vec2(TIME * 0.05, TIME * 0.02));
	float fine = value_noise(point * 2.7 - vec2(TIME * 0.03, TIME * 0.09));
	float body = broad * 0.68 + fine * 0.32;
	float seam = 1.0 - smoothstep(0.0, 0.07, abs(broad - fine * 0.85 - 0.08));
	vec3 color = mix(crust.rgb, molten.rgb, smoothstep(0.42, 0.72, body));
	color = mix(color, hot.rgb, max(seam, smoothstep(0.72, 0.88, body)));
	ALBEDO = color * (1.0 - smoothstep(fade_from, fade_to, length(ground_position)) * 0.85);
}
