shader_type spatial;
// The track of a lane: ground worn down by what walks it, painted from a texture that runs once along the
// whole lane. UV.x runs across it, UV.y in metres along it (LaneRoad). Its frayed edge fades into the
// ground round it and is then cut away, so the track stays opaque and lies under the dark like the rest of the ground.
render_mode cull_disabled;

#include "res://art/shaders/dark_point_ground.gdshaderinc"
#include "res://art/shaders/lane_span.gdshaderinc"

// How the cracks of the track lie, see ground_relief.gdshaderinc.
uniform sampler2D track_relief : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
// R how light the ground is, G the cracks that glow (lane_glow), A how much of it covers the floor.
uniform sampler2D track : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float track_length = 44.7;
uniform vec4 track_dark : source_color = vec4(0.215, 0.198, 0.24, 1.0);
uniform vec4 track_light : source_color = vec4(0.425, 0.395, 0.455, 1.0);

varying vec2 place;

struct Spot {
	Ground at;
	// Where in the texture of the track this is, how the texture lies on the ground, and how much of it shows.
	vec2 uv;
	mat2 lay;
	float shows;
};

vec4 track_at(sampler2D painting, vec2 offset, Spot spot) {
	return textureGrad(painting, spot.uv + spot.lay * offset, spot.lay * spot.at.across, spot.lay * spot.at.down);
}

// As ground_lie, with the track over it.
vec3 track_lie(vec2 offset, Spot spot) {
	vec4 stored = track_at(track_relief, offset, spot);
	vec2 slope = slope_of(stored) * vec2(track_width, track_length) * spot.lay;
	Ground at = spot.at;
	at.place += offset;
	return mix(ground_lie(at), vec3(slope, depth_of(stored)), stored.a * spot.shows);
}

float depth_below(vec2 offset, Spot spot) {
	return track_lie(offset, spot).z;
}

#include "res://art/shaders/crack_march.gdshaderinc"

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	Ground at = Ground(place, dFdx(place), dFdy(place));
	vec2 uv = lane_texture(UV, place, track_length);
	mat2 lay = uv_from_ground(uv, at.across, at.down);
	vec4 worn = texture(track, uv);
	float shows = lane_span(UV, place, worn.r);
	float cover = worn.a * shows;
	if (cover < 0.02) {
		discard;
	}
	Spot spot = Spot(at, uv, lay, shows);
	vec2 lean = look_lean((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 lie = track_lie(vec2(0.0), spot);
	vec2 shift = crack_shift(lean, look_depth(at.across, at.down), lie.z, spot);
	if (shift != vec2(0.0)) {
		worn = track_at(track, shift, spot);
		lie = track_lie(shift, spot);
		at.place += shift;
	}
	worn.r = without_cracks(worn.r, textureLod(track, uv, 5.0).r);
	ALBEDO = mix(ground_color(at), mix(track_dark.rgb, track_light.rgb, worn.r), worn.a * shows) * (1.0 - crack_shade * lie.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(relief_normal(lie.xy), 0.0)).xyz);
	ROUGHNESS = 1.0;
}
