shader_type spatial;
// Something left on the ground of the dark point map: claw marks, the paving of a lost hall, dried blood. A sheet laid
// flat just over the floor. What it does not cover is drawn as the ground there, then cut away, so it stays opaque and
// lies under the dark like the rest of the ground.
render_mode cull_disabled;

#include "res://art/shaders/dark_point_ground.gdshaderinc"

// R how light it is, G how much of it is stain, A how much of it covers the floor.
uniform sampler2D mark : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mark_relief : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
// Metres of the sheet, across and along.
uniform vec2 mark_size = vec2(6.4, 3.2);
uniform vec4 mark_dark : source_color = vec4(0.1, 0.1, 0.11, 1.0);
uniform vec4 mark_light : source_color = vec4(0.4, 0.39, 0.42, 1.0);
uniform vec4 stain : source_color = vec4(0.16, 0.07, 0.06, 1.0);
// How much deeper than a crack of the ground it goes.
uniform float depth_share : hint_range(0.0, 3.0) = 1.0;

varying vec2 place;

struct Spot {
	Ground at;
	// Where on the sheet this is, and how the sheet lies on the ground.
	vec2 uv;
	mat2 lay;
};

vec4 mark_at(sampler2D painting, vec2 offset, Spot spot) {
	return textureGrad(painting, spot.uv + spot.lay * offset, spot.lay * spot.at.across, spot.lay * spot.at.down);
}

// As ground_lie, with the mark over it.
vec3 mark_lie(vec2 offset, Spot spot) {
	vec4 stored = mark_at(mark_relief, offset, spot);
	vec2 slope = slope_of(stored) * mark_size * spot.lay;
	Ground at = spot.at;
	at.place += offset;
	return mix(ground_lie(at), vec3(slope, depth_of(stored)) * depth_share, stored.a);
}

float depth_below(vec2 offset, Spot spot) {
	return mark_lie(offset, spot).z / max(depth_share, 1.0);
}

#include "res://art/shaders/crack_march.gdshaderinc"

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	Ground at = Ground(place, dFdx(place), dFdy(place));
	Spot spot = Spot(at, UV, uv_from_ground(UV, at.across, at.down));
	vec4 left = mark_at(mark, vec2(0.0), spot);
	if (left.a < 0.02) {
		discard;
	}
	vec2 lean = look_lean((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 lie = mark_lie(vec2(0.0), spot);
	vec2 shift = crack_shift(lean, look_depth(at.across, at.down) * max(depth_share, 1.0), lie.z / max(depth_share, 1.0), spot);
	if (shift != vec2(0.0)) {
		left = mark_at(mark, shift, spot);
		lie = mark_lie(shift, spot);
		at.place += shift;
	}
	vec3 color = mix(mix(mark_dark.rgb, mark_light.rgb, left.r), stain.rgb * (0.5 + left.r), left.g);
	ALBEDO = mix(ground_color(at), color, left.a) * (1.0 - crack_shade * min(lie.z, 1.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(relief_normal(lie.xy), 0.0)).xyz);
	ROUGHNESS = 1.0;
}
