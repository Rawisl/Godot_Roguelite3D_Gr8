shader_type sky;

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
// Weather: tints the clouds and can show a moon. White tint and zero moon is the clear sky.
uniform vec3 tint : source_color = vec3(1.0);
uniform float moon : hint_range(0.0, 1.0) = 0.0;
uniform vec3 moon_color : source_color = vec3(1.0, 0.25, 0.2);
uniform vec3 moon_direction = vec3(0.55, 0.32, 0.77);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
// Weather: 1 turns the sky into a flat grey overcast, lighter at the horizon, with only a trace of
// the clouds left.
uniform float overcast : hint_range(0.0, 1.0) = 0.0;
uniform vec3 overcast_top : source_color = vec3(0.66, 0.69, 0.73);
uniform vec3 overcast_horizon : source_color = vec3(0.8, 0.82, 0.84);

void sky() {
	vec2 uv = SKY_COORDS;
	vec3 sky_color = texture(panorama, uv).rgb;
	float distance_to_seam = min(uv.x, 1.0 - uv.x);
	float seam_weight = 0.5 * (1.0 - smoothstep(0.0, 0.035, distance_to_seam));
	vec3 opposite_edge = texture(panorama, vec2(1.0 - uv.x, uv.y)).rgb;
	vec3 color = mix(sky_color, opposite_edge, seam_weight) * tint;
	if (overcast > 0.001) {
		vec3 grey = mix(overcast_horizon, overcast_top, smoothstep(0.0, 0.7, EYEDIR.y));
		float cloud = dot(color, vec3(0.299, 0.587, 0.114));
		color = mix(color, grey + (cloud - 0.6) * 0.06, overcast);
	}
	if (moon > 0.001) {
		float d = dot(EYEDIR, normalize(moon_direction));
		float disc = smoothstep(0.9965, 0.9975, d);
		float glow = pow(max(d, 0.0), 180.0) * 0.6;
		color = mix(color, moon_color * 1.3, disc * moon) + moon_color * glow * moon;
	}
	COLOR = color + vec3(0.55, 0.6, 0.7) * flash;
}
