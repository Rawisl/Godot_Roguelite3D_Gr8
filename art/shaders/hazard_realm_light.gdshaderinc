// Screen UV origin, aspect ratio, and radius in viewport heights.
uniform vec4 light_sweep = vec4(0.5, 0.5, 1.0, 100.0);
uniform float backdrop_fade = 1.0;

float hazard_light_edge(vec2 screen_uv) {
	return length((screen_uv - light_sweep.xy) * vec2(light_sweep.z, 1.0)) - light_sweep.w;
}

float hazard_light_amount(float edge) {
	float swept = 1.0 - smoothstep(-0.10, 0.04, edge);
	// The backdrop materials and the canvas mask share the fade.
	return sqrt(mix(swept * swept, 1.0, backdrop_fade));
}
