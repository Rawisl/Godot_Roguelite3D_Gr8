shader_type spatial;
// Ground the Black Dragon has set alight (DemonPool with black_dragon_ground.tres). Laid on a 1 x 1 quad scaled to the
// reach it stands for: a disc, a cone toward +Z with a half_arc under PI, or a band along Z with a strip.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/dragon_crust.gdshaderinc"

// Set per mesh (DemonPool): half the angle of a cone in radians, and length over width of a band, 0 for none.
uniform float half_arc : hint_range(0.0, 3.1416) = 3.1416;
uniform float strip = 0.0;

varying vec3 place;
varying vec2 metres;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	metres = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz)) * 0.5;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float depth = (1.0 - length(p)) * metres.y;
	if (half_arc < 3.14) {
		float r = length(p) * metres.y;
		float off = half_arc - abs(atan(p.x, p.y));
		// The slices of a fan run into each other.
		depth = min(depth, r * sin(clamp(off, -1.5708, 1.5708)) + 0.45);
	}
	if (strip > 0.0) {
		depth = min((1.0 - abs(p.x)) * metres.x, (1.0 - abs(p.y)) * metres.y);
	}
	vec4 ground = dragon_crust(place.xz, depth, 1.0, TIME, normalize(CAMERA_POSITION_WORLD - place));
	ALBEDO = ground.rgb;
	ALPHA = ground.a;
}
