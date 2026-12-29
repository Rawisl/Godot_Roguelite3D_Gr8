shader_type spatial;
// Light out of the cracks of a lane's track while enemies use the lane: they smoulder, and surges run down them
// toward the barrier. UV.x runs across the track, UV.y in metres along it (LaneRoad). Added over the picture, so it
// shows in the dark too. It comes in from the spawn zone with the fire of the crystals.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://art/shaders/lane_span.gdshaderinc"
#include "res://art/shaders/lane_catch.gdshaderinc"
#include "res://art/shaders/ground_relief.gdshaderinc"

uniform vec4 color : source_color = vec4(0.78, 0.35, 1.0, 1.0);
// The texture of dark_point_road: G the cracks, R the ground, A its cover.
uniform sampler2D track : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float track_length = 44.7;
// The light comes from the bottom of the cracks: they lie as in dark_point_road.
uniform sampler2D track_relief : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
// Metres from one surge to the next, metres a second they run, and metres of tail behind a surge.
uniform float pulse_gap = 9.0;
uniform float pulse_speed = 7.0;
uniform float pulse_tail = 6.0;
// Light of the cracks between two surges, what a surge adds, and what it throws on the ground around.
uniform float smoulder : hint_range(0.0, 2.0) = 0.5;
uniform float surge : hint_range(0.0, 4.0) = 1.3;
uniform float ground_light : hint_range(0.0, 1.0) = 0.2;

varying vec2 place;

struct Spot {
	vec2 uv;
	mat2 lay;
	vec2 across;
	vec2 down;
};

// Not a function: Direct3D, which browsers on Windows draw with, does not compile one that is handed a texture here.
#define TRACK_AT(painting, offset, spot) textureGrad(painting, spot.uv + spot.lay * (offset), spot.lay * spot.across, spot.lay * spot.down)

float depth_below(vec2 offset, Spot spot) {
	return depth_of(TRACK_AT(track_relief, offset, spot));
}

#include "res://art/shaders/crack_march.gdshaderinc"

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	// A lane asleep gives no light: folded to a point, it covers no pixel. Hiding it instead would leave its shader to
	// be compiled when the wave comes.
	if (level <= 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec2 uv = lane_texture(UV, place, track_length);
	vec2 across = dFdx(place);
	vec2 down = dFdy(place);
	Spot spot = Spot(uv, uv_from_ground(uv, across, down), across, down);
	vec2 lean = look_lean((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec4 worn = TRACK_AT(track, crack_shift(lean, look_depth(across, down), depth_below(vec2(0.0), spot), spot), spot);
	// The front of a surge is as uneven as the ground it runs over.
	float behind = mod(TIME * pulse_speed - UV.y + worn.r * 1.5, pulse_gap);
	float front = smoothstep(0.0, 0.5, behind) * pow(1.0 - clamp(behind / pulse_tail, 0.0, 1.0), 1.6);
	float light = worn.g * (smoulder + surge * front) + worn.a * worn.r * front * ground_light;
	ALBEDO = color.rgb * light * caught(UV.y) * lane_span(UV, place, worn.r);
}
