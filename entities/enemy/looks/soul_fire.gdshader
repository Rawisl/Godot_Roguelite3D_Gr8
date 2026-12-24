shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
// Soul fire with a body: each pixel walks through the flame inside its box and adds up what it meets,
// so it has depth and parallax and looks right from every side: thin at the rim, white where it is
// deep. The box runs from the flame's foot (y 0) to its tip (y 1) and is 1 wide; a soul is the same
// fire lying down with a round head.

uniform sampler2D noise : filter_linear, repeat_enable, hint_default_white;
uniform vec3 edge : source_color = vec3(0.36, 0.08, 0.86);
uniform vec3 body : source_color = vec3(0.68, 0.36, 1.0);
uniform vec3 heart : source_color = vec3(0.96, 0.89, 1.0);
// 0 a flame that splits into tongues, 1 a soul with a smooth head and a trailing tail.
uniform float soul : hint_range(0.0, 1.0) = 0.0;
uniform float speed = 1.0;
uniform float seed = 0.0;
// How far the tip is carried sideways (a soul on a curved path).
uniform float bend = 0.0;

const int STEPS = 14;

varying vec3 eye;
varying vec3 at;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float smoke(vec3 p, float t) {
	float a = texture(noise, vec2(p.x * 0.8 + p.z * 0.45, p.y * 0.36 - t * 0.5)).r;
	float b = texture(noise, vec2(p.z * 1.2 - p.x * 0.7 + 0.37, p.y * 0.62 - t * 0.85)).r;
	return a * 0.62 + b * 0.38;
}

float thickness(vec3 p, float t) {
	float y = p.y;
	float up = clamp(y, 0.0, 1.0);
	// The whole flame leans and snakes, more toward its tip.
	vec2 lean = vec2(sin(y * 5.0 - t * 5.2), cos(y * 4.3 - t * 4.4 + 1.3)) * mix(0.085, 0.05, soul) * up;
	lean.x += bend * up * up;
	vec2 q = p.xz - lean;
	float flame = 0.37 * smoothstep(-0.03, 0.22, y) * pow(1.0 - up, 0.8);
	float head = y < 0.16 ? sqrt(max(0.0, 1.0 - pow((y - 0.16) / 0.16, 2.0))) : pow(1.0 - (up - 0.16) / 0.84, 1.5);
	float wide = mix(flame, 0.36 * head, soul);
	float inside = 1.0 - length(q) / max(wide, 0.001);
	float torn = smoke(vec3(q.x, y, q.y) + seed, t) - 0.5;
	return inside + torn * mix(1.5 + 3.2 * up, 0.25 + 2.4 * up, soul) - up * mix(0.25, 0.2, soul);
}

void fragment() {
	vec3 way = normalize(at - eye);
	// Out of the box again: the nearest of the three far faces.
	vec3 far = (sign(way) * vec3(0.5, 0.5, 0.5) + vec3(0.0, 0.5, 0.0) - at) / (way + vec3(1e-5));
	float along = min(far.x, min(far.y, far.z));
	float stride = along / float(STEPS);
	float t = TIME * speed + seed;
	float deep = 0.0;
	vec3 p = at + way * stride * 0.5;
	for (int i = 0; i < STEPS; i++) {
		deep += smoothstep(0.0, 0.55, thickness(p, t)) * stride;
		p += way * stride;
	}
	if (deep < 0.004) {
		discard;
	}
	float up = clamp(p.y - way.y * along * 0.5, 0.0, 1.0);
	ALBEDO = mix(mix(edge, body, smoothstep(0.02, 0.16, deep)), heart, smoothstep(0.14, 0.4, deep + 0.1 * (0.4 - up)));
	ALPHA = 1.0 - exp(-deep * 15.0);
}
