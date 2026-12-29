// The panes the barrier of the dark point is made of (ShardMeshes.dome): which of them have come out, how one falls, and
// where the cracks run. Shared by the barrier and by its end in the film of a lost run, so that the two fit together.

// Middle of the panes that come out first (x, y, z), and how far the cracks have run from there and from two blows after it.
uniform vec4 wounds[3];
// Panes below the first number are gone, those up to the second are on their way, fall seconds after they came loose.
uniform float hole_from = 0.0;
uniform float hole_to = 0.0;
uniform float fall = 0.0;

const float GONE_AFTER = 1.25;

// How well a pane holds, 0 to 1: the nearer to the first wound the worse. The lowest row carries the line on the ground
// and never comes out.
float hold_of(vec3 middle, float chance) {
	if (middle.y < 1.3) {
		return 2.0;
	}
	return mix(chance, clamp(distance(middle, wounds[0].xyz) / (2.0 * length(middle)), 0.0, 1.0), 0.55);
}

// Seconds since a pane came loose, 0 while it holds.
float loose_for(vec3 middle, float chance) {
	float hold = hold_of(middle, chance);
	if (hold < hole_from) {
		return GONE_AFTER;
	}
	return hold < hole_to ? clamp(fall - fract(chance * 9.1) * 0.35, 0.0, GONE_AFTER) : 0.0;
}

mat3 turned(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 a = axis * (1.0 - c);
	return mat3(
			vec3(a.x * axis.x + c, a.x * axis.y + axis.z * s, a.x * axis.z - axis.y * s),
			vec3(a.y * axis.x - axis.z * s, a.y * axis.y + c, a.y * axis.z + axis.x * s),
			vec3(a.z * axis.x + axis.y * s, a.z * axis.y - axis.x * s, a.z * axis.z + c));
}

// 1 where a crack that ran so far has passed, 0 beyond its end.
float cracked_from(vec3 at, vec4 blow) {
	return smoothstep(blow.w, blow.w - 2.5, distance(at, blow.xyz)) * step(0.01, blow.w);
}

float cracked(vec3 at) {
	return max(cracked_from(at, wounds[0]), max(cracked_from(at, wounds[1]), cracked_from(at, wounds[2])));
}
