shader_type spatial;
// One puff of the Dan Khoi cloud: a soft round sprite that faces the camera, broken up by noise and
// drifting in place. INSTANCE_CUSTOM.x is its seed. Runs on game_time.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 dark_color : source_color = vec4(0.3, 0.29, 0.35, 1.0);
uniform vec4 light_color : source_color = vec4(0.72, 0.7, 0.77, 1.0);
uniform float density = 0.52;
uniform float game_time = 0.0;
uniform float fade = 1.0;

varying float seed;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), s.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), s.x), s.y);
}

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	vec4 centre = MODEL_MATRIX[3];
	centre.xyz += 0.18 * vec3(sin(game_time * 0.8 + seed), 0.6 * sin(game_time * 1.1 + seed * 1.7), cos(game_time * 0.7 + seed));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], centre);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = 0.65 * value_noise(p * 2.0 + seed + game_time * 0.25) + 0.35 * value_noise(p * 4.5 - seed - game_time * 0.4);
	float body = 1.0 - smoothstep(0.25, 1.0, length(p) + 0.45 * (n - 0.5));
	ALBEDO = mix(dark_color.rgb, light_color.rgb, clamp(n * 0.8 - p.y * 0.35 + 0.1, 0.0, 1.0));
	ALPHA = body * density * fade;
}
