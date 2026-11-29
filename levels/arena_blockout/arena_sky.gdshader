shader_type sky;

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;

void sky() {
	vec2 uv = SKY_COORDS;
	vec3 sky_color = texture(panorama, uv).rgb;
	float distance_to_seam = min(uv.x, 1.0 - uv.x);
	float seam_weight = 0.5 * (1.0 - smoothstep(0.0, 0.035, distance_to_seam));
	vec3 opposite_edge = texture(panorama, vec2(1.0 - uv.x, uv.y)).rgb;
	COLOR = mix(sky_color, opposite_edge, seam_weight);
}
