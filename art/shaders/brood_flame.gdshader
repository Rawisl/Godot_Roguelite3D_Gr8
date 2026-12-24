shader_type spatial;
// A bed of the Brood Queen's flames, one MultiMesh of cards (BroodFire). Each card stands on its own axis and turns round
// it to the camera; the flame on it is torn out of rising noise, so it has no outline of its own. INSTANCE_CUSTOM: x how
// hot it is, y its place along what burns, 0 to 1.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/brood_fire.gdshaderinc"

// Rounds of the noise a second, how far a flame leans about, how much of it is torn away.
uniform float rise = 0.75;
uniform float sway = 0.2;
uniform float tear : hint_range(0.0, 1.0) = 0.42;
uniform float brightness : hint_range(0.0, 2.0) = 0.9;
// Set by the script: seconds, how strong it burns, and how far along it is alight.
uniform float clock = 0.0;
uniform float power = 1.0;
uniform float lit = 1.0;

varying vec2 at;
varying float hot;
varying float chance;

void vertex() {
	chance = fract(sin(float(INSTANCE_ID) * 12.9898 + 4.1) * 43758.5453);
	hot = INSTANCE_CUSTOM.x;
	float alight = smoothstep(0.0, 0.06, lit - INSTANCE_CUSTOM.y + 0.001);
	vec3 up = (MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float wide = length((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 foot = MODEL_MATRIX[3].xyz;
	// It leaps and sinks, each to its own beat.
	float leap = 0.86 + 0.2 * sin(clock * (5.0 + chance * 4.0) + chance * 30.0) + 0.1 * sin(clock * 13.0 + chance * 50.0);
	float tall = power * alight * leap;
	vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - foot) + vec3(0.0001)) * (chance > 0.5 ? 1.0 : -1.0);
	float high = VERTEX.y;
	float bend = (sin(clock * 3.1 + chance * 20.0) + 0.5 * sin(clock * 7.3 + high * 3.0 + chance * 9.0)) * sway * high * high * wide;
	vec3 point = foot + up * high * tall + side * (VERTEX.x * wide * mix(0.35, 1.0, min(tall, 1.0)) + bend);
	at = vec2(VERTEX.x * 2.0, high);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(point, 1.0)).xyz;
}

void fragment() {
	float flow = clock * rise * (0.85 + chance * 0.4);
	vec2 spot = vec2(at.x * 0.24 + chance * 3.7, at.y * 0.42 - flow);
	float clouds = texture(noise_texture, spot).r;
	float wisps = texture(noise_texture, vec2(at.x * 0.3 + clouds * 0.18 + chance, at.y * 0.55 - flow * 1.7)).b;
	float noise = clouds * 0.62 + wisps * 0.38;
	// Bellied low down, drawn to a point; noise eats it from its sides and from above.
	float half_width = mix(0.55, 0.9, smoothstep(0.0, 0.25, at.y)) * pow(1.0 - at.y, 0.6);
	float across = abs(at.x + (clouds - 0.5) * 0.5 * at.y) / max(half_width, 0.02);
	float body = (1.0 - across) * 1.15 + 0.25 - at.y * 0.35;
	float left = torn_by(tear * (0.45 + at.y * 0.9) * noise * 1.9, body, 0.34);
	left *= smoothstep(0.0, 0.1, at.y) * (1.0 - smoothstep(0.82, 1.0, at.y)) * (1.0 - smoothstep(0.8, 1.0, abs(at.x)));
	float heat = body * (0.62 + 0.3 * hot) + (0.5 - noise) * 0.42 - at.y * 0.5 - 0.02;
	vec4 fire = burn(heat, left * brightness);
	ALBEDO = fire.rgb;
	ALPHA = fire.a;
}
