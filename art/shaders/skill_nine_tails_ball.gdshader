shader_type spatial;
// The fireballs of Nine Tails, one MultiMesh of quads. The instance's X axis is the way the ball flies (its
// length is how long the flame behind it is drawn, in metres) and the length of its Y axis is the ball's width;
// the quad turns round that axis to face the camera, with the head of the ball at the instance's origin. A
// white-yellow core, a shell of orange flame that licks and a tapering tail. Instance custom data: x a seed,
// y how far the ball has formed (0 to 1). game_time comes from the effect, so it holds on Pause; `flicker` 0
// (Reduce flashing) keeps the flame calmer.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.75, 1.0);
uniform vec4 flame_color : source_color = vec4(1.0, 0.5, 0.08, 1.0);
uniform vec4 deep_color : source_color = vec4(0.75, 0.14, 0.02, 1.0);
uniform float game_time = 0.0;
uniform float flicker = 1.0;

varying vec4 v_custom;
// Metres from the head: x along the flight (positive behind), y across.
varying vec2 v_at;
varying vec2 v_size;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise2(vec2 at) {
	vec2 i = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

void vertex() {
	vec3 head = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	float tail = length(axis);
	float width = length(MODEL_MATRIX[1].xyz);
	vec3 ahead = axis / max(tail, 0.0001);
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - head;
	vec3 side = normalize(cross(ahead, to_cam) + vec3(0.0001, 0.0, 0.0));
	float along = mix(-width * 0.6, tail + width * 0.3, UV.x);
	float across = (UV.y - 0.5) * width * 1.2;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(head - ahead * along + side * across, 1.0);
	v_at = vec2(along, across);
	v_size = vec2(tail, width);
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float seed = v_custom.x;
	float formed = v_custom.y;
	float radius = v_size.y * 0.5;
	float back = clamp(v_at.x / max(v_size.x, 0.001), 0.0, 1.0);
	float lick = noise2(vec2(v_at.x * 7.0 - game_time * 14.0, v_at.y * 9.0 + seed * 30.0)) - 0.5;
	// The head is round, the flame behind it narrows to nothing.
	float half_w = v_at.x < 0.0 ? sqrt(max(radius * radius - v_at.x * v_at.x, 0.0)) : radius * (1.0 - back * back);
	float d = abs(v_at.y + lick * radius * (0.3 + back) * mix(0.4, 1.0, flicker)) / max(half_w, 0.001);
	float shell = (1.0 - smoothstep(0.55, 1.0, d)) * (1.0 - back * 0.8);
	float core = 1.0 - smoothstep(0.2, 0.75, length(vec2(v_at.x * 0.8, v_at.y)) / radius);
	vec3 col = mix(flame_color.rgb, deep_color.rgb, clamp(back * 1.4 + d * 0.5, 0.0, 1.0)) * shell
			+ core_color.rgb * core * 1.3;
	ALBEDO = col * formed;
	ALPHA = 1.0;
}
