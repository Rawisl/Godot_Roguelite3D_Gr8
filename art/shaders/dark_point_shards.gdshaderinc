// The panes the barrier of the dark point is made of (ShardMeshes.dome): which of them have come out, how one falls, and
// where the cracks run over them. Shared by the barrier and by its end in the film of a lost run, so that the two fit together.

// Middle of the panes that come out first (x, y, z), and how far the cracks have run from there and from two blows after it.
uniform vec4 wounds[3];
// Panes below the first number are gone, those up to the second are on their way, fall seconds after they came loose.
uniform float hole_from = 0.0;
uniform float hole_to = 0.0;
uniform float fall = 0.0;

const float GONE_AFTER = 1.25;
// Cracks from one blow, not counting their forks.
const int CRACKS = 6;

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

// How near a pane is to coming out next: 1 for those by the holes there are.
float shaky(vec3 middle, float chance) {
	float hold = hold_of(middle, chance);
	return step(0.001, hole_to) * step(hole_to, hold) * step(hold, hole_to + 0.05);
}

float chance_of(float seed) {
	return fract(sin(seed * 78.233 + 3.71) * 43758.5453);
}

// Random between -0.5 and 0.5, in straight pieces: a line that follows it has kinks, not bends.
float kinks(float at, float seed) {
	float i = floor(at);
	return mix(chance_of(i + seed), chance_of(i + 1.0 + seed), at - i) - 0.5;
}

// One crack: `off` metres beside it, `along` its way that ends at `end`. Wide at the root, a hair at the tip.
float crack_line(float off, float along, float end, float wide, float pixel) {
	float width = wide * pow(max(1.0 - along / end, 0.0), 0.7);
	float line = 1.0 - smoothstep(width * 0.5, width * 0.5 + pixel, abs(off));
	return (line + 0.3 * exp(-abs(off) * 8.0)) * smoothstep(end, end * 0.85, along);
}

// The cracks of one blow (x, y, z; w metres they have run): a few of them from where it fell, no two as long or as wide,
// most with a fork further out, and the glass between them clear. pixel: metres a pixel covers.
float cracks_of(vec3 at, vec4 blow, float pixel) {
	vec3 from = at - blow.xyz;
	float far = length(from);
	if (blow.w < 0.01 || far > blow.w) {
		return 0.0;
	}
	vec3 out_way = normalize(blow.xyz);
	vec3 side = normalize(cross(out_way, vec3(0.0, 1.0, 0.01)));
	float turn = atan(dot(from, cross(side, out_way)), dot(from, side));
	float seed = floor(fract(dot(blow.xyz, vec3(0.731, 1.317, 0.519))) * 97.0);
	float found = 0.0;
	for (int i = 0; i < CRACKS; i++) {
		float own = seed + float(i) * 17.0;
		float luck = chance_of(own + 1.0);
		// Two run all the way, the rest stop short.
		float end = blow.w * (i < 2 ? mix(0.8, 1.0, luck) : mix(0.16, 0.62, luck * luck));
		if (far > end) {
			continue;
		}
		float heading = (float(i) * 0.382 + 0.16 * (chance_of(own + 2.0) - 0.5) + chance_of(seed)) * 6.28318;
		float bend = turn - heading;
		bend -= 6.28318 * floor(bend / 6.28318 + 0.5);
		if (abs(bend) > 1.4) {
			continue;
		}
		float stray = kinks(far * 0.8, own + 3.0) * min(far * 0.9, 1.7) + kinks(far * 2.7, own + 5.0) * min(far * 0.5, 0.35);
		float off = bend * far - stray;
		float wide = mix(0.05, 0.15, chance_of(own + 7.0)) * (i < 2 ? 1.2 : 0.8);
		found = max(found, crack_line(off, far, end, wide, pixel));
		float fork = end * mix(0.25, 0.6, chance_of(own + 9.0));
		float lean = mix(0.35, 0.95, chance_of(own + 11.0)) * (chance_of(own + 13.0) < 0.5 ? -1.0 : 1.0);
		if (far > fork && luck > 0.3) {
			float beside = off - lean * (far - fork) - kinks(far * 1.9, own + 15.0) * min(far - fork, 0.6);
			found = max(found, 0.75 * crack_line(beside, far - fork, (end - fork) * 0.8, wide * 0.6, pixel));
		}
	}
	return found;
}
