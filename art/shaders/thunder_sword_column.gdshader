shader_type spatial;
// The columns of lightning the last blow of the lightning sword calls down (thunder_strike.gd), all in one mesh.
// Each is a tall quad that turns about its foot to face the camera. UV: x -1..1 across, y metres above the
// ground; UV2: x its delay in seconds, y a number of its own; CUSTOM0: its foot.
// A white beam in a violet glow hits, splits into a few thin strands that jump, and breaks up from the top.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform float age = 0.0;
// Seconds a column shows, and the seconds it stays a whole beam.
uniform float life = 0.42;
uniform float beam_time = 0.1;
uniform float half_width = 0.95;
uniform float height = 10.0;
uniform float beam_width = 0.15;
uniform float strand_width = 0.045;
// Metres from a camera behind the commander at which a column starts to show, and shows in full: one that strikes
// right in front of it would cover the screen.
uniform vec2 near_eye = vec2(4.5, 9.0);

varying vec2 p;
varying flat vec2 own;
varying vec3 at_world;

void vertex() {
	vec3 foot = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 1.0)).xyz;
	vec3 look = PROJECTION_MATRIX[3][3] < 0.5 ? CAMERA_POSITION_WORLD - foot : INV_VIEW_MATRIX[2].xyz;
	vec2 flat_look = length(look.xz) > 0.001 ? normalize(look.xz) : vec2(0.0, 1.0);
	vec3 side = vec3(flat_look.y, 0.0, -flat_look.x);
	p = vec2(UV.x * half_width, UV.y);
	own = UV2;
	vec3 world = foot + side * p.x + vec3(0.0, p.y, 0.0);
	at_world = world;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float lived = age - own.x;
	float t = clamp(lived / life, 0.0, 1.0);
	float on = step(0.0, lived) * step(t, 0.999);
	float jump = floor(clock * jumps) + own.y * 31.0;
	float h = p.y / height;
	// It strikes from above: the first moments only its upper part is there.
	float down = 1.0 - clamp(lived / 0.035, 0.0, 1.0);
	float there = smoothstep(down - 0.05, down, h) * (1.0 - smoothstep(0.72, 1.0, h));

	float beam = 1.0 - smoothstep(beam_time * 0.7, beam_time * 2.2, lived);
	float foot = exp(-p.y / 0.28);
	float bow = (texture(noise_tex, vec2(p.y * 0.05 + own.y, jump * 0.131)).r - 0.5) * 0.2 * (1.0 - foot);
	vec4 acc = bolt(abs(p.x - bow), (beam_width * beam + strand_width * (1.0 - t)) * mix(1.0, 1.9, foot), mix(0.1, 0.25, beam));
	for (int i = 0; i < 3; i++) {
		float n = float(i) + 1.0;
		float loose = mix(0.12, 0.5, t) * smoothstep(0.0, 1.0, p.y);
		float bent = bow + ((texture(noise_tex, vec2(p.y * 0.07 + n * 0.29, own.y + (jump + n) * 0.097)).r - 0.5) * 1.6
				+ (texture(noise_tex, vec2(p.y * 0.31, own.y + n * 0.37 + jump * 0.273)).b - 0.5) * 0.35) * loose;
		acc = over(acc, bolt(abs(p.x - bent), strand_width * mix(1.0, 0.4, t), 0.05));
	}
	float torn = texture(noise_tex, vec2(p.y * 0.17 + own.y, jump * 0.071)).b;
	float whole = smoothstep(t * 1.7 - 0.95, t * 1.7 - 0.8, torn - h * 0.25);
	float shade = exp(-abs(p.x) / 0.22) * 0.35 * (1.0 - t);
	acc = over(acc, vec4(deep_color.rgb * shade, shade));
	float clear_of_eye = PROJECTION_MATRIX[3][3] < 0.5 ? smoothstep(near_eye.x, near_eye.y, distance(CAMERA_POSITION_WORLD, at_world)) : 1.0;
	acc *= on * clear_of_eye * there * whole * (1.0 - smoothstep(0.75, 1.0, abs(p.x) / half_width)) * (1.0 - smoothstep(0.7, 1.0, t));
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
