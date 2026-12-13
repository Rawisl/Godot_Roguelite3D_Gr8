shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// The dark the intro film takes place in: ground that only shows near the soul's fire, with one
// thin ring running out from each ripple.

const int RINGS = 10;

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

/// The light of the portal on the ground: where it stands, how bright, how far open.
uniform vec3 portal_light : source_color = vec3(1.0, 0.83, 0.60);
uniform vec3 portal = vec3(0.0);

varying vec3 world;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float soil = 0.6 * noise(p * 0.7) + 0.3 * noise(p * 2.3) + 0.2 * noise(p * 7.0);
	vec3 color = ground * (0.55 + 0.9 * soil);
	color += speck * step(0.985, hash(floor(p * 3.0))) * smoothstep(0.22, 0.05, length(fract(p * 3.0) - 0.5));
	for (int i = 0; i < RINGS; i++) {
		float age = ring_ages[i];
		if (age < 0.0 || age > 3.2) {
			continue;
		}
		float off = length(p - ring_origins[i].xz) - age * ring_speed;
		color += ring_color * exp(-off * off * 260.0) * (1.0 - smoothstep(1.4, 3.2, age));
	}
	float away = length(p - soul.xz);
	color += fire * (0.5 + 0.7 * soil) * soul_glow * (0.13 * exp(-away * away * 0.55) + 0.028 * exp(-away * away * 0.07));
	if (portal.y > 0.0) {
		// Widens and fades with the distance, and the fox throws a shadow into it.
		float near = p.y - portal.x;
		float width = 0.75 + 0.2 * portal.z + max(near, 0.0) * 0.42;
		float fall = near > 0.0 ? 1.0 / (1.0 + near * 0.55 + near * near * 0.16) : exp(near * 2.2);
		float pool = portal.y * exp(-p.x * p.x / (width * width)) * fall;
		float behind = p.y - soul.z;
		pool *= 1.0 - 0.55 * exp(-p.x * p.x / (0.10 + max(behind, 0.0) * 0.10)) * smoothstep(-0.15, 0.2, behind) * exp(-max(behind, 0.0) * 0.45);
		color += portal_light * pool * (0.34 + 0.20 * soil);
	}
	ALBEDO = color;
}
