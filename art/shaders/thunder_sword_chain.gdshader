shader_type spatial;
// The lightning that jumps from one enemy to the next (weapon_fx_manager.gd) or down out of the sky (thunder_gather.gd): one quad laid from the node's origin
// along `way`, turned to the camera. UV.x is the share of the way, UV.y -1..1 across. A white line in a violet rim
// jumps from shape to shape between two ends that stay put, thinner branches fork off it, and with `age` it breaks up.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform vec3 way = vec3(0.0, 0.0, 2.0);
uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
// Metres: half the band's width, half the main line's thickness, how far it strays.
uniform float half_width = 0.6;
uniform float line_width = 0.06;
uniform float wander = 0.55;
// Turns of the line in a metre: fewer for a long bolt.
uniform float crook = 1.6;
uniform int branches : hint_range(0, 4) = 3;
// Under "Reduce flashing": one steady dim line.
uniform bool calm = false;

varying float reach;

void vertex() {
	vec3 from = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 at = from + way * UV.x;
	vec3 to_eye = PROJECTION_MATRIX[3][3] > 0.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD - at);
	reach = length(way);
	vec3 side = normalize(cross(way / max(reach, 0.001), to_eye) + vec3(0.0, 0.0001, 0.0));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + side * UV.y * half_width, 1.0)).xyz;
}

void fragment() {
	float along = UV.x * reach;
	float side = UV.y * half_width;
	float jump = calm ? seed * 17.0 : floor(clock * jumps) + seed * 17.0;
	// Both ends stay on the enemies.
	float pinned = smoothstep(0.0, 0.3, UV.x) * smoothstep(0.0, 0.3, 1.0 - UV.x);
	float middle = stray(along * crook, seed * 9.0, jump) * wander * pinned;
	float torn = texture(noise_tex, vec2(along * 0.5 + seed * 5.0, jump * 0.057)).b;
	float whole = smoothstep(age * 1.3 - 0.25, age * 1.3 - 0.08, torn);
	vec4 acc = bolt(abs(side - middle), line_width * mix(1.0, 0.35, age), 0.1) * whole;
	if (!calm) {
		for (int i = 0; i < branches; i++) {
			float n = float(i);
			float root = fract(seed * 3.7 + n * 0.37) * 0.7 + 0.05;
			float run = UV.x - root;
			float turn = mod(n, 2.0) < 0.5 ? 1.0 : -1.0;
			float line = middle + turn * run * reach * 0.55 + stray(along * crook * 1.4, n + 2.0, jump) * 0.12;
			float shown = step(0.0, run) * (1.0 - smoothstep(0.1, 0.32, run)) * whole;
			acc = over(acc, bolt(abs(side - line), line_width * 0.42 * shown, 0.04) * shown);
		}
	}
	float hem = 1.0 - smoothstep(0.75, 1.0, abs(UV.y));
	acc *= hem * (1.0 - age * age) * (calm ? 0.6 : 1.0);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
