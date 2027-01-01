shader_type spatial;
// The flames round a unit under the blood moon: an upright billboard set a little behind it, black in the middle, with
// a bright red rim torn into tongues that rise. Mixed, not added, so the black stays black on a red field.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.02, 0.0, 0.01, 1.0);
uniform vec4 mid_color : source_color = vec4(0.3, 0.0, 0.03, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.04, 0.1, 1.0);
// Above 1 the rim takes part in the glow of the scene.
uniform float glow : hint_range(0.0, 8.0) = 2.2;
uniform float strength : hint_range(0.0, 1.0) = 0.95;
// Times the width and the height of the unit's own aura.
uniform vec2 size_mult = vec2(1.55, 1.8);
// Metres behind the unit, as seen by the camera.
uniform float set_back = 0.4;
uniform float rise_speed = 2.2;
// How far the rim is torn.
uniform float ragged = 1.0;
// The sparks that break off above.
uniform float ember_strength : hint_range(0.0, 1.0) = 0.9;

varying flat float seed;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 in_cell = fract(at);
	vec2 weight = in_cell * in_cell * (3.0 - 2.0 * in_cell);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), weight.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), weight.x), weight.y);
}

void vertex() {
	seed = float(INSTANCE_ID) * 7.31;
	vec3 toward = INV_VIEW_MATRIX[2].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), toward));
	vec3 flat_toward = normalize(cross(side, vec3(0.0, 1.0, 0.0)));
	float tall = length(MODEL_MATRIX[1].xyz);
	vec4 origin = MODEL_MATRIX[3];
	// Grows upward from the feet.
	origin.y += tall * (size_mult.y - 1.0) * 0.5;
	origin.xyz -= flat_toward * set_back;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(side * length(MODEL_MATRIX[0].xyz) * size_mult.x, 0.0),
			vec4(0.0, tall * size_mult.y, 0.0, 0.0),
			vec4(flat_toward, 0.0),
			origin);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float up = 1.0 - UV.y;
	float slow = noise(vec2(x * 2.2 + seed, up * 3.0 - TIME * rise_speed));
	float fast = noise(vec2(x * 7.0 - seed, up * 4.0 - TIME * rise_speed * 1.7));
	// 0 in the middle of the flame, 1 at its torn border; narrower toward the top.
	float out_at = abs(x) / mix(0.85, 0.35, up);
	out_at += (slow - 0.5) * ragged * (0.4 + up);
	out_at += smoothstep(0.4, 1.0, up + (fast - 0.5) * 1.1) * 1.3;
	vec3 color = mix(core_color.rgb, mid_color.rgb, smoothstep(0.2, 0.55, out_at));
	color = mix(color, edge_color.rgb * glow, smoothstep(0.55, 0.8, out_at));
	float body = (1.0 - smoothstep(0.88, 1.02, out_at)) * smoothstep(0.0, 0.07, up) * strength;
	float ember = smoothstep(0.78, 0.86, noise(vec2(x * 9.0 + seed * 2.0, up * 9.0 - TIME * rise_speed * 3.0)))
			* smoothstep(0.4, 0.6, up) * (1.0 - smoothstep(0.85, 1.0, up)) * (1.0 - smoothstep(0.5, 0.9, abs(x)));
	ALBEDO = mix(color, edge_color.rgb * glow, ember);
	ALPHA = max(body, ember * ember_strength);
}
