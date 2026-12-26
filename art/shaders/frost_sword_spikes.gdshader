shader_type spatial;
// The crystals the last blow of the ice sword drives out of the ground, one mesh for the whole circle
// (frost_burst.gd, IceCrystals). Each of them shoots up from its foot as the cold gets there, stands a moment and
// breaks up into nothing, the inner ones first. UV: x across a face, y up the crystal; UV2: x its share of the way
// out (0..1), y a number of its own; CUSTOM0: its foot.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_opaque, blend_mix;

#include "res://art/shaders/frost_sword.gdshaderinc"

// Seconds since the slam, and the seconds the cold takes to the rim, a crystal to stand up, and to stand.
uniform float age = 0.0;
uniform float grow_time = 0.45;
uniform float pop_time = 0.1;
uniform float stay_time = 0.42;
uniform float break_time = 0.3;
uniform float solid : hint_range(0.0, 1.0) = 0.86;

varying vec3 stands;
varying float broken;
varying float own;
varying vec3 facing;

void vertex() {
	own = UV2.y;
	float lived = age - UV2.x * grow_time;
	float up_share = clamp(lived / pop_time, 0.0, 1.0);
	// It shoots a little past its height and settles.
	float height = up_share * (1.0 + 0.22 * sin(up_share * PI)) * step(0.0, lived);
	broken = clamp((lived - pop_time - stay_time * mix(0.8, 1.35, own)) / break_time, 0.0, 1.0);
	vec3 foot = CUSTOM0.xyz;
	// Until the cold is there it is a single point, so nothing of it shows on the ground ahead.
	float thick = mix(0.5, 1.0, height) * step(0.0001, height);
	VERTEX = foot + (VERTEX - foot) * vec3(thick, height, thick) * (1.0 - broken * 0.25);
	stands = VERTEX;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float across = min(UV.x, 1.0 - UV.x) * 2.0;
	// Faces turned to the sky and to one side are light, the others hold the deep blue.
	float face = 0.5 + 0.5 * dot(facing, normalize(vec3(-0.45, 0.62, 0.64)));
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float vein = texture(noise_tex, vec2(UV.x * 0.35 + own * 5.0, UV.y * 0.8 + own * 3.0)).g;
	float edge = 1.0 - smoothstep(0.0, 0.22, across);
	float light = face * 0.55 + rim * 0.35 + edge * 0.4 + smoothstep(0.7, 1.0, vein) * 0.35 + smoothstep(0.55, 1.0, UV.y) * 0.3 - 0.12;
	float grain = texture(noise_tex, stands.xy * 0.6 + stands.zz * 0.37 + own).b;
	float left = 1.0 - smoothstep(grain - 0.12, grain, broken * 1.15);
	// Bright where it is breaking.
	light += (1.0 - smoothstep(0.0, 0.2, grain - broken * 1.15)) * step(0.001, broken) * 0.6;
	ALBEDO = ice_ramp(clamp(light, 0.0, 1.0)) * brightness;
	ALPHA = clamp(left * mix(solid * 0.75, 1.0, max(edge, rim)) * smoothstep(0.0, 0.08, UV.y), 0.0, 1.0);
}
