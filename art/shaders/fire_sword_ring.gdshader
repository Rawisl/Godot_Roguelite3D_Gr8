shader_type spatial;
// Fire that opens from one point, facing the camera at the blade, when the sword catches fire (fire_ignite.gd).
// `open` is the rim's radius as a part of the quad's half size, `age` 0..1 its life. The fire runs out from
// the middle in rays; the middle goes first, the rim turns from yellow to red and stays longest.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/fire_sword.gdshaderinc"

uniform float open : hint_range(0.0, 1.0) = 0.7;
uniform float age : hint_range(0.0, 1.0) = 0.2;
uniform float seed = 0.0;
uniform float rim_width = 0.042;
uniform float ragged = 0.07;
// How much of the fire inside the rim shows: enemies stand in it.
uniform float body : hint_range(0.0, 1.0) = 0.8;
// 0 lies as the node lies, 1 turns to the camera.
uniform bool faces_camera = false;
uniform float strength = 1.0;

varying vec2 at;

void vertex() {
	at = UV * 2.0 - 1.0;
	if (faces_camera) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	float r = length(at);
	float turn = atan(at.y, at.x) / 6.2831853;
	float rays = texture(noise_tex, vec2(turn * 3.0 + seed, r * 0.45 - clock * 0.9)).r;
	float veins = texture(noise_tex, vec2(turn * 7.0 - seed, r * 1.1 - clock * 1.3)).g;
	float s = rays * 0.6 + veins * 0.4;
	float rim_r = open * (1.0 - ragged * (1.0 - s));
	float within = 1.0 - smoothstep(rim_r - 0.012, rim_r + 0.012, r);
	float part = r / max(rim_r, 0.001);

	// The hole that eats the middle.
	float left = smoothstep(age * 1.75 - 0.45, age * 1.75 - 0.05, part * 0.85 + (s - 0.5) * 0.5);
	float heat = 0.78 - age * 1.0 + (s - 0.5) * 0.85 - part * 0.12;
	float a = within * left * smoothstep(0.08, 0.42, heat) * (1.0 - smoothstep(0.5, 0.85, age)) * body;

	float rim = exp(-abs(r - rim_r) / rim_width) * mix(0.55, 1.0, s) * (1.0 - smoothstep(0.7, 1.0, age));
	float rim_heat = mix(0.98, 0.2, smoothstep(0.05, 0.75, age)) + (s - 0.5) * 0.2;

	vec4 acc = vec4(fire_ramp(heat) * a, a * fire_cover(heat));
	acc = vec4(fire_ramp(rim_heat) * rim, rim * 0.5) + acc * (1.0 - rim * 0.5);
	// Nothing may reach the quad's straight sides.
	acc *= strength * (1.0 - smoothstep(0.86, 1.0, r));
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
