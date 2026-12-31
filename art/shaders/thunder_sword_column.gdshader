shader_type spatial;
// The columns of lightning the lightning sword's dragon calls down (thunder_columns.gd), instances of one tall quad
// that turns about its foot, the instance's own place, to face the camera. INSTANCE_CUSTOM: x the age in seconds, y a
// number of its own, 0..1. UV: x -1..1 across, y metres above the ground.
// A white beam in a violet glow hits, splits into a few thin strands that jump, and breaks up from the top.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

// Seconds a column shows, and the seconds it stays a whole beam.
uniform float life = 0.42;
uniform float beam_time = 0.1;
uniform float half_width = 0.95;
uniform float height = 10.0;
uniform float beam_width = 0.15;
uniform float strand_width = 0.045;
// How stout it is as a whole; the great bolts out of the storm are stouter.
uniform float stout = 1.0;
// Metres from a camera behind the commander at which a column starts to show, and shows in full: one that strikes
// right in front of it would cover the screen.
uniform vec2 near_eye = vec2(4.5, 9.0);

varying vec2 p;
varying vec3 at_world;
varying flat float age;
varying flat float seed;

void vertex() {
	age = INSTANCE_CUSTOM.x;
	seed = INSTANCE_CUSTOM.y;
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 look = PROJECTION_MATRIX[3][3] < 0.5 ? CAMERA_POSITION_WORLD - foot : INV_VIEW_MATRIX[2].xyz;
	vec2 flat_look = length(look.xz) > 0.001 ? normalize(look.xz) : vec2(0.0, 1.0);
	vec3 side = vec3(flat_look.y, 0.0, -flat_look.x);
	p = vec2(UV.x * half_width, UV.y);
	vec3 world = foot + side * p.x + vec3(0.0, p.y, 0.0);
	at_world = world;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float t = clamp(age / life, 0.0, 1.0);
	float on = step(t, 0.999);
	float jump = floor(clock * jumps) + seed * 31.0;
	float h = p.y / height;
	vec2 q = p / stout;
	// It strikes from above: the first moments only its upper part is there.
	float down = 1.0 - clamp(age / 0.035, 0.0, 1.0);
	float there = smoothstep(down - 0.05, down, h) * (1.0 - smoothstep(0.72, 1.0, h));

	float beam = 1.0 - smoothstep(beam_time * 0.7, beam_time * 2.2, age);
	float foot = exp(-q.y / 0.28);
	float bow = (texture(noise_tex, vec2(q.y * 0.05 + seed, jump * 0.131)).r - 0.5) * 0.2 * (1.0 - foot);
	vec4 acc = bolt(abs(q.x - bow), (beam_width * beam + strand_width * (1.0 - t)) * mix(1.0, 1.9, foot), mix(0.1, 0.25, beam));
	for (int i = 0; i < 3; i++) {
		float n = float(i) + 1.0;
		float loose = mix(0.12, 0.5, t) * smoothstep(0.0, 1.0, q.y);
		float bent = bow + ((texture(noise_tex, vec2(q.y * 0.07 + n * 0.29, seed + (jump + n) * 0.097)).r - 0.5) * 1.6
				+ (texture(noise_tex, vec2(q.y * 0.31, seed + n * 0.37 + jump * 0.273)).b - 0.5) * 0.35) * loose;
		acc = over(acc, bolt(abs(q.x - bent), strand_width * mix(1.0, 0.4, t), 0.05));
	}
	float torn = texture(noise_tex, vec2(q.y * 0.17 + seed, jump * 0.071)).b;
	float whole = smoothstep(t * 1.7 - 0.95, t * 1.7 - 0.8, torn - h * 0.25);
	float shade = exp(-abs(q.x) / 0.22) * 0.35 * (1.0 - t);
	acc = over(acc, vec4(deep_color.rgb * shade, shade));
	// Its glow is round at the foot, not cut off along the ground.
	acc *= smoothstep(-0.1, 0.3, q.y - abs(q.x) * abs(q.x) * 1.6);
	float clear_of_eye = PROJECTION_MATRIX[3][3] < 0.5 ? smoothstep(near_eye.x, near_eye.y, distance(CAMERA_POSITION_WORLD, at_world)) : 1.0;
	acc *= on * clear_of_eye * there * whole * (1.0 - smoothstep(0.75, 1.0, abs(p.x) / half_width)) * (1.0 - smoothstep(0.7, 1.0, t));
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
