shader_type spatial;
// The breath of the Brood Queen as a stream of flames (BroodBreath), one MultiMesh of cards: each is torn off at her
// mouth, shot out over the cone of the blow, swells, cools from white over violet to smoke, and starts again. The shader
// places them. INSTANCE_CUSTOM: x where in its flight a flame starts, y how far aside it goes, -1 to 1, z how high, 0 to 1,
// w how large.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/brood_fire.gdshaderinc"

// Metres a flame is long and wide where it is largest, and how high the stream stands at its end.
uniform vec2 tongue = vec2(5.0, 2.6);
uniform float height = 2.4;
// Flights a second.
uniform float pace = 2.3;
uniform float brightness : hint_range(0.0, 2.0) = 0.62;
// Set by the script: the mouth in the space of the mesh, half the cone in radians, its reach, half the width of the
// mouth; seconds, and the second it was shut, far off while it is open.
uniform vec3 mouth = vec3(0.0, 2.0, 4.0);
uniform float half_arc = 0.48;
uniform float reach = 12.0;
uniform float throat = 0.32;
uniform float clock = 0.0;
uniform float shut_at = 1000.0;

varying float age;
varying vec2 at;
varying float edge;
varying float chance;

// Where a flame is at a share of its flight.
vec3 place(float t, float aside, float high) {
	float away = mix(length(mouth.xz), reach * 0.95, t);
	float open = smoothstep(0.0, 0.6, t);
	float turn = aside * half_arc * open * 0.94;
	vec3 spot = vec3(sin(turn) * away + aside * throat * (1.0 - open), 0.0, cos(turn) * away);
	spot.x += mouth.x * (1.0 - t) * (1.0 - t);
	spot.y = mix(mouth.y + (high - 0.5) * throat * 1.6, 0.7 + high * height * mix(0.4, 1.0, t), 1.0 - pow(1.0 - t, 1.9));
	return spot;
}

void vertex() {
	chance = INSTANCE_CUSTOM.x;
	float speed = pace * mix(0.85, 1.2, fract(chance * 7.13));
	age = fract(clock * speed + chance);
	float started = clock - age / speed;
	// None before the first breath, none after the last.
	float lives = step(-0.02, started) * step(started, shut_at);
	float t = pow(age, 0.75);
	vec3 middle = (MODEL_MATRIX * vec4(place(t, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z), 1.0)).xyz;
	vec3 next = (MODEL_MATRIX * vec4(place(t + 0.05, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z), 1.0)).xyz;
	vec3 ahead = normalize(next - middle + vec3(0.0001));
	vec3 side = normalize(cross(ahead, CAMERA_POSITION_WORLD - middle)) * (fract(chance * 13.7) > 0.5 ? 1.0 : -1.0);
	edge = abs(INSTANCE_CUSTOM.y);
	float size = mix(0.2, 1.0, smoothstep(0.0, 0.65, t)) * INSTANCE_CUSTOM.w * lives;
	vec3 point = middle + ahead * (VERTEX.y - 0.55) * tongue.x * mix(1.0, 0.8, t) * size + side * VERTEX.x * tongue.y * size;
	point.y = max(point.y, 0.06);
	at = vec2(VERTEX.x * 2.0, VERTEX.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(point, 1.0)).xyz;
}

void fragment() {
	float clouds = texture(noise_texture, vec2(at.x * 0.3 + chance * 5.1, at.y * 0.4 - age * 0.55 + chance)).r;
	float wisps = texture(noise_texture, vec2(at.x * 0.35 + clouds * 0.2 + chance * 2.0, at.y * 0.5 - age * 0.9)).b;
	float noise = clouds * 0.55 + wisps * 0.45;
	// Round in front, drawn out behind.
	float half_width = sqrt(max(at.y, 0.0)) * sqrt(max(1.0 - at.y, 0.0)) * 1.7;
	float body = (1.0 - abs(at.x) / max(half_width, 0.02)) * 1.1 + 0.1;
	float left = torn_by(noise * (0.35 + 0.75 * age), body, 0.4) * (1.0 - smoothstep(0.72, 1.0, age)) * (1.0 - smoothstep(0.85, 1.0, abs(at.x)));
	float heat = 1.08 - age * 1.0 - edge * 0.3 + (body - 0.6) * 0.35 + (0.5 - noise) * 0.5;
	vec4 fire = burn(heat, left * brightness);
	ALBEDO = fire.rgb;
	ALPHA = fire.a;
}
