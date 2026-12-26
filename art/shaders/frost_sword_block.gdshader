shader_type spatial;
// The block of ice round a frozen enemy (ice_block.gd): clear in the middle of its faces, so the unit in it shows,
// with bright edges, white cracks and dark blue hollows. One MultiMesh draws them all (ice_blocks.gd); INSTANCE_CUSTOM:
// x brings it up from the ground, y takes it apart in lumps and z is a number of its own, each 0..1.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_mix;

#include "res://art/shaders/frost_sword.gdshaderinc"

uniform float clear_alpha : hint_range(0.0, 1.0) = 0.2;

varying vec3 local;
varying vec3 facing;
varying flat float own;
varying flat float grown;
varying flat float broken;
varying flat float seed;

void vertex() {
	own = UV2.y;
	grown = INSTANCE_CUSTOM.x;
	broken = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z;
	float up = grown * (1.0 + 0.25 * sin(grown * PI));
	VERTEX *= vec3(mix(0.6, 1.0, grown), up, mix(0.6, 1.0, grown)) * (1.0 + broken * 0.14);
	local = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.0, 0.09, min(UV.x, 1.0 - UV.x));
	float sill = 1.0 - smoothstep(0.0, 0.06, min(UV.y, 1.0 - UV.y));
	float face = 0.5 + 0.5 * dot(facing, normalize(vec3(-0.45, 0.62, 0.64)));
	vec2 q = vec2(local.x + local.z * 0.7, local.y) * 0.42 + own * 3.0 + seed;
	float hollow = texture(noise_tex, q).r;
	float crack = smoothstep(0.74, 0.92, texture(noise_tex, q * 0.8 + 0.37).g);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	// A band of light that wanders over the faces.
	float glint = pow(0.5 + 0.5 * sin(local.y * 3.0 + local.x * 1.7 - clock * 1.9 + own * 6.0), 14.0) * 0.35;
	float lines = clamp(edge * 0.8 + sill * 0.45 + crack * 0.6, 0.0, 1.0);
	float light = face * 0.45 + own * 0.18 + rim * 0.3 + lines * 0.55 + glint - smoothstep(0.55, 0.25, hollow) * 0.3;
	float grain = texture(noise_tex, q * 1.7).b;
	float left = 1.0 - smoothstep(grain - 0.12, grain, broken * 1.15);
	light += (1.0 - smoothstep(0.0, 0.2, grain - broken * 1.15)) * step(0.001, broken) * 0.6;
	ALBEDO = ice_ramp(clamp(light, 0.0, 1.0)) * brightness;
	ALPHA = clamp(clear_alpha * mix(0.75, 1.3, smoothstep(0.55, 0.3, hollow)) + lines * 0.5 + rim * 0.4 + glint, 0.0, 0.94) * left * step(0.01, grown);
}
