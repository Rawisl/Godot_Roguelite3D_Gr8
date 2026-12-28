shader_type sky;

// The sky over the ash plain: a red horizon under slow smoke, mountain ranges and three volcanoes
// drawn on the horizon itself, so there is something to see in every direction at no geometry.
// Nothing lights the scene from it: the level takes its ambient light from a plain colour.

uniform vec4 horizon : source_color = vec4(0.36, 0.1, 0.045, 1.0);
uniform vec4 middle : source_color = vec4(0.2, 0.05, 0.045, 1.0);
uniform vec4 zenith : source_color = vec4(0.045, 0.018, 0.03, 1.0);
uniform vec4 smoke : source_color = vec4(0.075, 0.042, 0.045, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.38, 0.07, 1.0);
uniform vec4 far_range : source_color = vec4(0.17, 0.052, 0.042, 1.0);
uniform vec4 near_range : source_color = vec4(0.075, 0.032, 0.035, 1.0);

float hash_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash_cell(cell + vec2(0.0, 1.0)), hash_cell(cell + vec2(1.0, 1.0)), blend.x),
		blend.y
	);
}

void sky() {
	float height = EYEDIR.y;
	float turn = atan(EYEDIR.z, EYEDIR.x);
	// Ranges are read off a circle, so they meet themselves all the way round.
	vec2 round_about = vec2(cos(turn), sin(turn));

	vec3 color = mix(horizon.rgb, middle.rgb, smoothstep(0.0, 0.16, height));
	color = mix(color, zenith.rgb, smoothstep(0.16, 0.65, height));

	vec2 plane = EYEDIR.xz / (max(height, 0.0) + 0.14);
	float body = value_noise(plane * 1.1 + vec2(TIME * 0.012, 0.0)) * 0.65
			+ value_noise(plane * 3.0 - vec2(0.0, TIME * 0.022)) * 0.35;
	float cloud = smoothstep(0.42, 0.72, body) * smoothstep(0.02, 0.2, height);
	color = mix(color, smoke.rgb, cloud * 0.85);
	// The fire below lights the rim of each bank of smoke, nearest the horizon most.
	float lit = smoothstep(0.36, 0.46, body) * (1.0 - smoothstep(0.46, 0.6, body));
	color += ember.rgb * lit * (1.0 - smoothstep(0.03, 0.4, height)) * 0.22;

	float range = 0.035 + 0.11 * value_noise(round_about * 5.0 + 3.0) + 0.025 * value_noise(round_about * 21.0);
	if (height < range) {
		color = mix(far_range.rgb, horizon.rgb, 1.0 - smoothstep(0.0, range, height));
	}

	// Three volcanoes: (bearing, height of the peak, slope).
	vec3 peaks[3] = { vec3(-1.95, 0.25, 0.75), vec3(-0.5, 0.19, 0.85), vec3(2.55, 0.16, 0.7) };
	for (int i = 0; i < 3; i++) {
		float off = atan(sin(turn - peaks[i].x), cos(turn - peaks[i].x));
		float flank = peaks[i].y - abs(off) * peaks[i].z * (0.8 + 0.4 * value_noise(vec2(off * 30.0, float(i))));
		float side = min(flank, peaks[i].y * 0.82 + 0.006 * value_noise(vec2(off * 90.0, 2.0)));
		float above = height - peaks[i].y * 0.82;
		color += ember.rgb * exp(-(off * off * 180.0 + above * above * 260.0)) * 0.8;
		if (height < side) {
			color = mix(near_range.rgb, horizon.rgb, (1.0 - smoothstep(0.0, 0.09, height)) * 0.75);
			// A stream down the near face.
			float wander = off - 0.03 * sin(height * 70.0 + float(i) * 2.0);
			float stream = (1.0 - smoothstep(0.004, 0.012, abs(wander))) * smoothstep(0.01, 0.06, height);
			color += ember.rgb * stream * 0.7;
		}
	}

	float near = 0.012 + 0.045 * value_noise(round_about * 9.0 + 17.0) + 0.012 * value_noise(round_about * 37.0);
	if (height < near) {
		color = mix(near_range.rgb, horizon.rgb, (1.0 - smoothstep(0.0, near, height)) * 0.8);
	}
	COLOR = mix(color, horizon.rgb, 1.0 - smoothstep(-0.02, 0.004, height));
}
