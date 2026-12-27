shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// The ground of the journey (journey_road.gd): the dark of the intro film, and over it the land the fox has come to, which
// spreads from the place it entered it. 0 the dark, 1 the gate, 2 the ice cave, 3 the fire, 4 the dark point.

const int RINGS = 10;
const float YAW = 0.7853982;

uniform vec3 ground : source_color = vec3(0.055, 0.058, 0.078);
uniform vec3 speck : source_color = vec3(0.10, 0.105, 0.13);
uniform vec3 ring_color : source_color = vec3(0.15, 0.16, 0.19);
uniform vec3 fire : source_color = vec3(1.0, 0.68, 0.38);
uniform float ring_speed = 6.2;
uniform vec3 soul;
uniform float soul_glow = 0.0;
uniform vec3 ring_origins[RINGS];
/// Seconds since each ripple began, negative before it.
uniform float ring_ages[RINGS];

/// The land there was, the land that comes, where from, and how far it has come.
uniform int land_before = 0;
uniform int land_now = 0;
uniform vec3 land_origin;
uniform float land_reach = 0.0;
uniform float film_time = 0.0;

varying vec3 world;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 hash2(vec2 p) {
	return vec2(hash(p), hash(p + 17.3));
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// How far the nearest joint between two stones is.
float joint(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float first = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 near = vec2(float(x), float(y));
			float d = length(near + hash2(cell + near) - f);
			if (d < first) {
				second = first;
				first = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return second - first;
}

vec3 land(int which, vec2 p, float soil) {
	float across = p.x * cos(YAW) - p.y * sin(YAW);
	if (which == 1) {
		float road = 1.0 - smoothstep(0.9, 1.9, abs(across) + 0.6 * noise(p * 1.1));
		float tufts = step(0.74, noise(p * 3.1)) * step(0.45, noise(p * 0.45));
		vec3 color = vec3(0.050, 0.085, 0.062) * (0.5 + 0.9 * soil);
		color += vec3(0.030, 0.065, 0.030) * tufts * (1.0 - road);
		return mix(color, vec3(0.115, 0.092, 0.066) * (0.55 + 0.8 * soil), road);
	}
	if (which == 2) {
		float cracks = 1.0 - smoothstep(0.0, 0.05, joint(p * 0.42));
		float sheen = smoothstep(0.55, 0.9, noise(p * 0.8 + 3.0));
		return vec3(0.030, 0.066, 0.108) * (0.5 + 0.9 * soil) + vec3(0.02, 0.09, 0.13) * sheen + vec3(0.05, 0.22, 0.30) * cracks;
	}
	if (which == 3) {
		float side = smoothstep(0.7, 2.6, abs(across));
		float seam = joint(p * 0.34 + 0.15 * noise(p * 1.7));
		float beat = 0.75 + 0.25 * sin(film_time * 1.7 + noise(p * 0.3) * 9.0);
		vec3 color = vec3(0.082, 0.040, 0.030) * (0.5 + 0.9 * soil);
		color += vec3(1.0, 0.23, 0.02) * (1.0 - smoothstep(0.0, 0.10, seam)) * side * beat * 0.75;
		color += vec3(1.0, 0.62, 0.14) * (1.0 - smoothstep(0.0, 0.035, seam)) * side * beat * 0.7;
		return color + vec3(0.16, 0.030, 0.006) * (1.0 - smoothstep(0.0, 0.42, seam)) * side;
	}
	if (which == 4) {
		float cracks = 1.0 - smoothstep(0.0, 0.045, joint(p * 0.30 + 0.2 * noise(p)));
		return vec3(0.052, 0.036, 0.074) * (0.5 + 0.9 * soil) + vec3(0.34, 0.03, 0.16) * cracks * (0.6 + 0.4 * sin(film_time * 1.3 + p.x));
	}
	return ground * (0.55 + 0.9 * soil);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float soil = 0.6 * noise(p * 0.7) + 0.3 * noise(p * 2.3) + 0.2 * noise(p * 7.0);
	float away = length(p - soul.xz);
	float behind = land_reach - length(p - land_origin.xz) + (noise(p * 0.9) - 0.5) * 1.6;
	vec3 color = land(behind > 0.0 ? land_now : land_before, p, soil);
	// The land is lit round the fox and goes back into the dark further off.
	color = mix(ground * (0.55 + 0.9 * soil), color, 0.25 + 0.75 * exp(-away * away / 190.0));
	color += speck * step(0.985, hash(floor(p * 3.0))) * smoothstep(0.22, 0.05, length(fract(p * 3.0) - 0.5));
	color += ring_color * 1.6 * exp(-abs(behind) * 2.4) * (1.0 - smoothstep(16.0, 26.0, land_reach)) * step(0.01, land_reach);
	for (int i = 0; i < RINGS; i++) {
		float age = ring_ages[i];
		if (age < 0.0 || age > 3.2) {
			continue;
		}
		float off = length(p - ring_origins[i].xz) - age * ring_speed;
		color += ring_color * exp(-off * off * 260.0) * (1.0 - smoothstep(1.4, 3.2, age));
	}
	color += fire * (0.5 + 0.7 * soil) * soul_glow * (0.13 * exp(-away * away * 0.55) + 0.028 * exp(-away * away * 0.07));
	ALBEDO = color;
}
