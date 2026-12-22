shader_type spatial;
// The frozen ground a big slime leaves: a ragged sheet of ice with veins, a frosted rim and glints.
// spread runs 0..1 as it freezes outward, fade 1..0 as it melts.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float spread = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform vec3 deep : source_color = vec3(0.05, 0.27, 0.55);
uniform vec3 mid : source_color = vec3(0.24, 0.66, 0.92);
uniform vec3 pale : source_color = vec3(0.87, 0.98, 1.0);

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1.0, 0.0)).x, u.x),
			mix(hash2(i + vec2(0.0, 1.0)).x, hash2(i + vec2(1.0)).x, u.x), u.y);
}

// Distance to the nearest border between two cells.
float veins(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	float first = 8.0;
	float second = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			float d = length(g + hash2(n + g) - f);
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

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	vec2 around = p / max(r, 0.001);
	float edge = (0.72 + 0.2 * noise(around * 3.0 + seed) + 0.08 * noise(around * 11.0 + seed)) * spread;
	if (r > edge) {
		discard;
	}
	float border = smoothstep(edge - 0.16, edge - 0.02, r);
	float vein = 1.0 - smoothstep(0.0, 0.07, veins(p * 3.1 + seed));
	vec2 cell = floor(p * 24.0);
	float glint = step(0.975, hash2(cell + seed).x) * pow(0.5 + 0.5 * sin(TIME * 5.0 + hash2(cell).y * 6.283), 4.0);
	vec3 color = mix(deep, mid, noise(p * 2.6 + seed) * 0.8 + r * 0.3);
	color = mix(color, pale, clamp(vein * 0.6 + border * border + glint, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = clamp(0.62 + 0.3 * border + 0.25 * vein + glint, 0.0, 1.0) * fade;
}
