shader_type spatial;
// The track of a lane: ground worn down by what walks it, painted from a texture that runs once along the
// whole lane. UV.x runs across it, UV.y in metres along it (LaneRoad). Its frayed edge fades into the
// ground round it and is then cut away, so the track stays opaque and lies under the dark like the rest of the ground.
render_mode cull_disabled;

#include "res://art/shaders/dark_point_ground.gdshaderinc"
#include "res://art/shaders/lane_span.gdshaderinc"

// R how light the ground is, G the cracks that glow (lane_glow), A how much of it covers the floor.
uniform sampler2D track : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float track_length = 44.7;
uniform vec4 track_dark : source_color = vec4(0.215, 0.198, 0.24, 1.0);
uniform vec4 track_light : source_color = vec4(0.425, 0.395, 0.455, 1.0);

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec4 worn = texture(track, lane_texture(UV, place, track_length));
	float cover = worn.a * lane_span(UV, place, worn.r);
	if (cover < 0.02) {
		discard;
	}
	ALBEDO = mix(ground_color(place), mix(track_dark.rgb, track_light.rgb, worn.r), cover);
	ROUGHNESS = 1.0;
}
