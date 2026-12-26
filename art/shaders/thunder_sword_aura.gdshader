shader_type spatial;
// The light round the lightning sword's dragon, on a unit quad `size` metres to each side: behind the head, facing the camera,
// a dark violet haze with arcs that jump off it; flat on the ground under it, a pool of violet light with
// crooked lines running over it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform vec4 haze_color : source_color = vec4(0.30, 0.08, 0.72, 1.0);
uniform bool on_ground = false;
uniform float size = 2.4;
// Metres it is drawn further from the camera, so the head is always in front of it.
uniform float behind = 1.2;
uniform float haze_alpha : hint_range(0.0, 1.0) = 0.6;
uniform float arc_width = 0.05;
uniform float grown : hint_range(0.0, 1.0) = 1.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;

varying vec2 p;

void vertex() {
	p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0);
	if (!on_ground) {
		vec3 middle = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		middle += normalize(PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, -1.0) : middle) * behind;
		VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(middle + vec3(p * size, 0.0), 1.0)).xyz;
	} else {
		VERTEX = vec3(p.x * size, 0.0, -p.y * size);
	}
}

void fragment() {
	float r = length(p);
	float jump = floor(clock * jumps * 0.6);
	float hem = 1.0 - smoothstep(0.8, 1.0, r);
	float haze = pow(max(1.0 - r, 0.0), 1.7) * haze_alpha * (1.0 + flash * 0.6) * grown;
	vec4 acc = vec4(mix(haze_color.rgb, rim_color.rgb, haze) * haze, haze * (on_ground ? 0.45 : 0.75));
	float turn = atan(p.y, p.x) / 6.2831853;
	if (on_ground) {
		float level = texture(noise_tex, p * size * 0.13 + jump * 0.17).r;
		float line = abs(fract(level * 3.0) - 0.5) * 2.0;
		float where = smoothstep(0.5, 0.7, texture(noise_tex, p * size * 0.2 + jump * 0.29).b) * (1.0 - smoothstep(0.35, 0.8, r));
		acc = over(bolt(line, 0.09, 0.12) * where * grown * 0.8, acc);
	} else {
		for (int i = 0; i < 5; i++) {
			float n = float(i);
			float beat = floor(clock * mix(6.0, 10.0, fract(n * 0.618)) + n * 0.4);
			float lies = texture(noise_tex, vec2(beat * 0.237 + n * 0.41, 0.6)).b;
			float on = step(0.45, texture(noise_tex, vec2(beat * 0.419, n * 0.37 + 0.1)).b);
			float off = (fract(turn - lies - n * 0.2 + 0.5) - 0.5) * 6.2831853 * r * size;
			float bent = stray(r * size * 0.9, n + 0.3, jump + n * 5.0) * 0.55 * r;
			float shown = on * smoothstep(0.24, 0.34, r) * (1.0 - smoothstep(0.55 + lies * 0.25, 0.7 + lies * 0.25, r)) * grown;
			acc = over(bolt(abs(off - bent), arc_width * mix(1.2, 0.4, r) * shown, 0.05) * shown, acc);
		}
	}
	acc *= hem;
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
