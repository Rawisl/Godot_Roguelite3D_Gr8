shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// A figure of the intro film: one flat colour with a little light from above and a brighter rim.
// It comes in with the ripple that spreads over the ground and goes by crumbling into grains.

uniform vec3 tint : source_color = vec3(1.0, 0.1, 0.08);
uniform float base_light = 0.22;
uniform float top_light = 0.75;
uniform float rim_light = 0.60;
/// Where the ripple starts, how far it has come, and how bright its front is on the figures.
uniform vec3 ripple_origin;
uniform float ripple_radius = 999.0;
uniform float front_glow = 1.2;
/// 1 whole, 0 gone.
uniform float presence : hint_range(0.0, 1.0) = 1.0;
/// 0 steady, 1 a bad picture, above 1.2 torn apart with false colours.
uniform float glitch = 0.0;
uniform float film_time = 0.0;
/// Turns the figure into white light, for the one that waits at the end.
uniform bool glowing = false;
uniform vec3 glow_body : source_color = vec3(0.97, 0.98, 1.0);
uniform vec3 glow_rim : source_color = vec3(0.81, 0.91, 1.0);

varying vec3 world;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float band = floor(world.y * 9.0);
	float tick = floor(film_time * 11.0);
	clip.x += glitch * step(0.72, hash(vec3(band, tick, 3.0))) * (hash(vec3(band, tick, 7.0)) - 0.5) * 0.35;
	POSITION = clip;
}

void fragment() {
	float behind = ripple_radius - length(world.xz - ripple_origin.xz);
	if (behind < 0.0 || hash(floor(world * 26.0)) > presence) {
		discard;
	}
	if (glitch > 0.0 && (fract(world.y * 22.0 - film_time * 2.0) < 0.22 * glitch
			|| hash(vec3(floor(world.y * 14.0), floor(film_time * 13.0), 1.0)) < 0.16 * glitch)) {
		discard;
	}
	vec3 up = normalize((VIEW_MATRIX * vec4(0.35, 1.0, 0.2, 0.0)).xyz);
	// Rounding can take the dot product past 1, and pow() of a negative number is undefined.
	float facing_away = max(1.0 - abs(dot(NORMAL, VIEW)), 0.0);
	float rim = pow(facing_away, 2.24);
	vec3 light = tint * (base_light + top_light * pow(max(dot(NORMAL, up), 0.0), 1.5) + rim_light * rim);
	light += tint * front_glow * exp(-behind * 1.6);
	if (glitch > 1.2) {
		float torn = step(0.8, hash(vec3(floor(world.y * 5.0), floor(film_time * 9.0), 4.0)));
		light = mix(light, light.brg * 0.9 + vec3(0.5, 0.35, 0.4), torn * 0.75);
	}
	if (glowing) {
		light = glow_body * (0.40 + 0.28 * pow(max(dot(NORMAL, up), 0.0), 1.2)) + glow_rim * pow(facing_away, 2.4) * (0.80 + 0.10 * sin(film_time * 3.0));
	}
	ALBEDO = light;
}
