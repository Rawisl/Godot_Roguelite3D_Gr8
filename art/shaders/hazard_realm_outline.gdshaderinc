uniform float rim_radius = 15.6;
uniform vec3 pad_circles[5];

// Union of the floor and its five shelves. The shelf centers extend out from the floor as it opens.
float island_edge(vec2 ground, float scale, float pad_extension) {
	float distance_to_edge = length(ground) - rim_radius * scale;
	for (int i = 0; i < 5; i++) {
		vec3 pad = pad_circles[i];
		vec2 center = pad.xy * scale * pad_extension;
		distance_to_edge = min(distance_to_edge, length(ground - center) - pad.z * scale);
	}
	return distance_to_edge;
}
