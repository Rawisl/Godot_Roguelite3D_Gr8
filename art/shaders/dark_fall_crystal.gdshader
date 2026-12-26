shader_type spatial;
// The big crystal of the dark point as it dies (DarkFall): it glows by itself over the dark, cracks along the borders of
// its pieces, and the pieces fly.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;

const int PIECES = 16;
uniform vec4 crack_color : source_color = vec4(0.9, 0.98, 1.0, 1.0);
// The middle of each piece.
uniform vec3 pieces[PIECES];
// 0 out, 1 as in play.
uniform float light = 1.0;
// How far up the crystal the cracks have come, 0 to 1.
uniform float cracked = 0.0;
uniform float height = 3.8;
// Seconds since it burst, below 0 before.
uniform float burst = -1.0;

varying vec3 place;
varying vec3 face;

mat3 turned(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 a = axis * (1.0 - c);
	return mat3(
			vec3(a.x * axis.x + c, a.x * axis.y + axis.z * s, a.x * axis.z - axis.y * s),
			vec3(a.y * axis.x - axis.z * s, a.y * axis.y + c, a.y * axis.z + axis.x * s),
			vec3(a.z * axis.x + axis.y * s, a.z * axis.y - axis.x * s, a.z * axis.z + c));
}

void vertex() {
	place = VERTEX;
	face = NORMAL;
	if (burst > 0.0) {
		vec3 middle = CUSTOM0.xyz;
		float chance = CUSTOM0.w;
		vec3 out_way = normalize(vec3(middle.x, 0.0, middle.z) + vec3(chance - 0.5, 0.0, fract(chance * 9.1) - 0.5));
		vec3 axis = normalize(vec3(fract(chance * 3.7) - 0.5, 0.5, chance - 0.5));
		vec3 speed = out_way * mix(3.0, 9.0, fract(chance * 11.3)) + vec3(0.0, mix(1.0, 6.5, fract(chance * 5.7)), 0.0);
		// Thrown hard, then slowed by the air.
		float t = (1.0 - exp(-1.8 * burst)) / 1.8;
		mat3 turn = turned(axis, t * mix(4.0, 14.0, chance));
		VERTEX = middle + turn * (VERTEX - middle) + speed * t + vec3(0.0, -4.5 * burst * burst, 0.0);
		VERTEX.y = max(VERTEX.y, -0.6);
		face = turn * NORMAL;
	}
}

void fragment() {
	float first = 1000.0;
	float second = 1000.0;
	for (int i = 0; i < PIECES; i++) {
		float d = distance(place, pieces[i]);
		if (d < first) {
			second = first;
			first = d;
		} else if (d < second) {
			second = d;
		}
	}
	// From the foot upward, ragged.
	float reach = cracked * 1.25 - place.y / height - 0.12 * sin(place.x * 9.0 + place.z * 7.0);
	float open = smoothstep(0.0, 0.12, reach);
	float line = open * (1.0 - smoothstep(0.015, 0.05, second - first));
	float halo = open * exp(-(second - first) * 9.0);
	float shade = 0.72 + 0.42 * dot(normalize(face), normalize(vec3(0.4, 0.8, 0.45)));
	float ember = 0.35 * (1.0 - smoothstep(0.3, 1.0, burst));
	ALBEDO = COLOR.rgb * shade * light * 1.25 + crack_color.rgb * (line * max(light, ember) + halo * 0.35 * light);
	ALPHA = 1.0;
}
