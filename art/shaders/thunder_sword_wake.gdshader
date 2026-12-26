shader_type spatial;
// The lightning that winds round the dragon's body (thunder_dragon_look.gd), a band along its spine. VERTEX is a
// place on the spine, NORMAL points along it, UV: x metres behind the head, y -1..1 across; the band turns to the
// camera here. Crooked cords that wind round the body, each broken off here and there, in a dark violet haze.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform vec4 haze_color : source_color = vec4(0.30, 0.08, 0.72, 1.0);
uniform float half_width = 1.1;
// Metres beside the spine the cords wind, behind the head and at the tail.
uniform vec2 winds = vec2(0.56, 0.24);
uniform float wake_length = 4.6;
uniform float cord = 0.05;
uniform float grown : hint_range(0.0, 1.0) = 1.0;

varying vec2 at;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize(NORMAL + vec3(0.0, 0.0001, 0.0));
	vec3 to_eye = PROJECTION_MATRIX[3][3] > 0.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD - world);
	vec3 side = normalize(cross(along, to_eye) + vec3(0.0, 0.0001, 0.0));
	at = vec2(UV.x, UV.y * half_width);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world + side * at.y, 1.0)).xyz;
}

void fragment() {
	float share = clamp(at.x / wake_length, 0.0, 1.0);
	float left = (1.0 - smoothstep(0.75, 1.0, share)) * grown;
	float jump = floor(clock * jumps * 0.6);
	float thick = mix(winds.x, winds.y, share);
	float haze = exp(-abs(at.y) / (thick * 0.62)) * left * 0.62;
	vec4 acc = vec4(haze_color.rgb * haze, haze * 0.72);
	for (int i = 0; i < 3; i++) {
		float n = float(i);
		float wind = sin(at.x * 2.4 + clock * 7.0 + n * 2.094) * thick;
		float bent = wind + stray(at.x * 0.55, n * 2.3 + 0.4, jump + n * 3.0) * 0.42;
		// Each one is there only here and there, never in the same places for long.
		float torn = texture(noise_tex, vec2(at.x * 0.13 + n * 0.37, floor(clock * 7.0 + n * 0.33) * 0.083)).b;
		float there = smoothstep(0.52, 0.64, torn) * left;
		acc = over(bolt(abs(at.y - bent), cord * mix(1.0, 0.6, share) * there, 0.07) * there, acc);
	}
	acc *= 1.0 - smoothstep(0.8, 1.0, abs(at.y) / half_width);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
