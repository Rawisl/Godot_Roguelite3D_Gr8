// Cracks and soot on the fortress wall as it loses HP. FortressDamageFx drives fortress_wear (0 whole,
// 1 about to fall); shows_wear marks the materials of the wall, so towers sharing a shader stay clean.
// The including shader writes wear_position and wear_normal (world space) in vertex().

global uniform float fortress_wear;
uniform bool shows_wear = false;
// A wall of timber splits in long lines along its grain; masonry breaks into angular pieces.
uniform bool wear_wood = false;

varying vec3 wear_position;
varying vec3 wear_normal;

vec2 wear_hash(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

float wear_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wear_hash(cell).x, wear_hash(cell + vec2(1.0, 0.0)).x, f.x),
			mix(wear_hash(cell + vec2(0.0, 1.0)).x, wear_hash(cell + vec2(1.0, 1.0)).x, f.x), f.y);
}

// Distance to the nearest border between two cells of a jittered grid: thin angular lines.
float wear_crack_distance(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float nearest = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			float d = length(offset + wear_hash(cell + offset) - f);
			if (d < nearest) {
				second = nearest;
				nearest = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return second - nearest;
}

vec3 wear_surface(vec3 albedo, vec3 position, vec3 normal) {
	float wear = fortress_wear;
	vec3 face = abs(normalize(normal));
	vec2 planar = face.x > face.z ? position.zy : position.xy;
	planar = face.y > 0.71 ? position.xz : planar;

	// Cracks only inside patches, which spread as the wear grows.
	float patch_edge = mix(0.85, 0.2, wear);
	float in_patch = smoothstep(patch_edge, patch_edge + 0.1, wear_noise(planar * 0.45 + 17.0));
	vec2 grain = wear_wood ? vec2(3.2, 0.3) : vec2(1.1);
	vec2 jagged = planar * grain + (vec2(wear_noise(planar * 2.7), wear_noise(planar * 2.7 + 9.0)) - 0.5) * 0.55;
	float width = mix(0.035, 0.085, wear);
	float crack = (1.0 - smoothstep(width * 0.4, width, wear_crack_distance(jagged))) * in_patch;

	float soot_edge = mix(0.92, 0.32, wear);
	float blot = wear_noise(planar * vec2(0.55, 0.38) + 5.0) * 0.7 + wear_noise(planar * 1.9) * 0.3;
	float soot = smoothstep(soot_edge, soot_edge + 0.25, blot);

	albedo *= 1.0 - soot * wear * 0.7;
	return mix(albedo, vec3(0.055, 0.045, 0.04), crack * 0.92);
}
