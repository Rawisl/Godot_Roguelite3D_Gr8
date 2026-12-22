shader_type spatial;
// Light out of the cracks of a lane's track while enemies use the lane: they smoulder, and surges run down them
// toward the barrier. UV.x runs across the track, UV.y in metres along it (LaneRoad). Added over the picture, so it
// shows in the dark too. LaneGuide sets level.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://art/shaders/lane_span.gdshaderinc"

uniform vec4 color : source_color = vec4(0.78, 0.35, 1.0, 1.0);
// The texture of dark_point_road: G the cracks, R the ground, A its cover.
uniform sampler2D track : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float track_length = 44.7;
// 0 asleep, 1 fully awake.
uniform float level : hint_range(0.0, 1.0) = 0.0;
// Metres from one surge to the next, metres a second they run, and metres of tail behind a surge.
uniform float pulse_gap = 9.0;
uniform float pulse_speed = 7.0;
uniform float pulse_tail = 6.0;
// Light of the cracks between two surges, what a surge adds, and what it throws on the ground around.
uniform float smoulder : hint_range(0.0, 2.0) = 0.5;
uniform float surge : hint_range(0.0, 4.0) = 1.3;
uniform float ground_light : hint_range(0.0, 1.0) = 0.2;

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec4 worn = texture(track, lane_texture(UV, place, track_length));
	// The front of a surge is as uneven as the ground it runs over.
	float behind = mod(TIME * pulse_speed - UV.y + worn.r * 1.5, pulse_gap);
	float front = smoothstep(0.0, 0.5, behind) * pow(1.0 - clamp(behind / pulse_tail, 0.0, 1.0), 1.6);
	float light = worn.g * (smoulder + surge * front) + worn.a * worn.r * front * ground_light;
	ALBEDO = color.rgb * light * level * lane_span(UV, place, worn.r);
}
