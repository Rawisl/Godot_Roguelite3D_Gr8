// The shape of a lane's track: the stretch of it that shows, and how it opens out at both ends to meet the round
// ground it runs between. Shared by the track and the light out of its cracks.

// Where it starts, in metres from the middle of the spawn zone, and where it ends, in metres along the lane.
uniform float track_start = 0.0;
uniform float track_end = 44.7;
// Metres from the middle of the map to the middle of a spawn zone.
uniform float lane_from_middle = 52.0;
// Width of the strip it is drawn on and of the texture, in metres.
uniform float strip_width = 12.0;
uniform float track_width = 7.2;
// How much wider it is where it starts and ends, and the metres that takes to narrow down again.
uniform float mouth = 0.75;
uniform float mouth_length = 4.5;

// Metres to the start and to the end, both measured to the round edge there and not straight across.
vec2 lane_ends(vec2 uv, vec2 place) {
	float across = (uv.x - 0.5) * strip_width;
	return vec2(length(vec2(across, uv.y)) - track_start, track_end - lane_from_middle + length(place));
}

// Where in the texture this spot lies.
vec2 lane_texture(vec2 uv, vec2 place, float texture_length) {
	vec2 ends = max(lane_ends(uv, place), 0.0) / mouth_length;
	float wide = 1.0 + mouth * (exp(-ends.x * ends.x) + exp(-ends.y * ends.y));
	return vec2(0.5 + (uv.x - 0.5) * strip_width / (track_width * wide), uv.y / texture_length);
}

// How much of the track shows; rough, 0 to 1, frays both ends.
float lane_span(vec2 uv, vec2 place, float rough) {
	vec2 frayed = lane_ends(uv, place) + (rough - 0.5) * 2.0;
	return smoothstep(-1.6, 0.6, frayed.x) * smoothstep(-1.6, 0.6, frayed.y);
}
