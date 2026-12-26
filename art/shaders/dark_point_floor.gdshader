shader_type spatial;
// The floor of the dark point map.

#include "res://art/shaders/dark_point_ground.gdshaderinc"

varying vec2 place;

struct Spot {
	Ground at;
};

float depth_below(vec2 offset, Spot spot) {
	spot.at.place += offset;
	return ground_lie(spot.at).z;
}

#include "res://art/shaders/crack_march.gdshaderinc"

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	Ground at = Ground(place, dFdx(place), dFdy(place));
	vec2 lean = look_lean((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 lie = ground_lie(at);
	vec2 shift = crack_shift(lean, look_depth(at.across, at.down), lie.z, Spot(at));
	if (shift != vec2(0.0)) {
		at.place += shift;
		lie = ground_lie(at);
	}
	ALBEDO = ground_color(at) * (1.0 - crack_shade * lie.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(relief_normal(lie.xy), 0.0)).xyz);
	ROUGHNESS = 1.0;
}
