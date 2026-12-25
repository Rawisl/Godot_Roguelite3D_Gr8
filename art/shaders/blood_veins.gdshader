shader_type spatial;
// Veins that show through skin (BloodVeins): a thin shell, dark but for branching lines whose light runs to the heart.
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/soft_body.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform float stand_off = 0.02;
uniform float per_metre = 1.7;
uniform float vein_width : hint_range(0.01, 0.4) = 0.075;
// Metres between two waves of light, and how fast they run.
uniform float wave_gap = 1.6;
uniform float wave_speed = 2.4;
// Set by the script; heart is a point of the world, reach how far from it the veins are lit.
uniform float power = 0.0;
uniform float clock = 0.0;
uniform vec3 heart = vec3(0.0);
uniform float reach = 100.0;

varying vec3 at;
varying vec3 facing;
varying float away;

void vertex() {
	at = VERTEX;
	facing = abs(NORMAL);
	VERTEX = bent(VERTEX + NORMAL * stand_off);
	away = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, heart);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = facing.y > max(facing.x, facing.z) ? at.xz : (facing.x > facing.z ? at.zy : at.xy);
	p *= per_metre;
	p += 0.35 * vec2(noise(p * 1.7), noise(p * 1.7 + 9.0));
	float trunk = 1.0 - smoothstep(vein_width * 0.35, vein_width, abs(noise(p) - 0.5));
	float twig = 1.0 - smoothstep(vein_width * 0.3, vein_width * 0.8, abs(noise(p * 2.6 + 4.0) - 0.5));
	float vein = max(trunk, twig * 0.55);
	float wave = pow(0.5 + 0.5 * sin(6.28318 * (away + clock * wave_speed) / wave_gap), 3.0);
	float lit = 1.0 - smoothstep(reach - 0.7, reach, away);
	// The edge of what is left burns brightest.
	float edge = lit * smoothstep(reach - 1.6, reach - 0.4, away) * step(reach, 50.0);
	vec3 color = mix(glow_color.rgb, core_color.rgb, clamp(wave * 0.3 + edge * 0.8, 0.0, 1.0));
	ALBEDO = color * vein * (0.4 + wave * 0.8 + edge * 1.2) * lit * min(power, 1.6);
}
