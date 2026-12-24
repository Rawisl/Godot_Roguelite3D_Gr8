shader_type spatial;
// The lightning the dragon draws behind its head (thunder_dragon_look.gd), a band along the way it flew. VERTEX is
// a place on that way, NORMAL points along it, UV: x metres behind the head, y -1..1 across; the band turns to the
// camera here. A thick bright cord that thins out, two more that wind round it, in a dark violet haze.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform vec4 haze_color : source_color = vec4(0.30, 0.08, 0.72, 1.0);
uniform float half_width = 0.95;
uniform float wake_length = 4.6;
uniform float cord = 0.13;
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
	float left = (1.0 - share) * grown;
	float jump = floor(clock * jumps);
	float loose = smoothstep(0.0, 0.35, share);
	float haze = exp(-abs(at.y) / mix(0.34, 0.12, share)) * left * 0.8;
	vec4 acc = vec4(haze_color.rgb * haze, haze * 0.72);
	for (int i = 0; i < 3; i++) {
		float n = float(i);
		float wind = sin(at.x * mix(2.1, 3.2, n * 0.5) + clock * 16.0 + n * 2.094) * mix(0.10, 0.34, loose) * step(0.5, n);
		float bent = wind + stray(at.x * 0.8, n * 2.3 + 0.4, jump + n * 3.0) * mix(0.25, 0.95, loose);
		// Each one breaks off somewhere else.
		float torn = texture(noise_tex, vec2(at.x * 0.21 + n * 0.37, jump * 0.043)).b;
		float whole = smoothstep(0.0, 0.18, left * 1.35 - torn * 0.9);
		acc = over(bolt(abs(at.y - bent), cord * mix(1.0, 0.42, step(0.5, n)) * mix(1.0, 0.35, share), 0.1) * whole * left, acc);
	}
	acc *= 1.0 - smoothstep(0.8, 1.0, abs(at.y) / half_width);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
