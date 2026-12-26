shader_type spatial;
// The barrier of the dark point as it is lost (DarkFall), as a wall of loose triangles over the curtain of light: nothing
// at first, then cracks run along their edges from the blows, and at last every triangle falls for itself.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 crack_color : source_color = vec4(0.55, 0.85, 1.0, 1.0);
// Two blows: the point they land on, and the metres their cracks have run.
uniform vec4 blows[2];
// Seconds since it burst, below 0 before.
uniform float burst = -1.0;

varying float crack;
varying float gone;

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
	vec3 middle = CUSTOM0.xyz;
	float chance = CUSTOM0.w;
	crack = 0.0;
	for (int i = 0; i < 2; i++) {
		crack = max(crack, smoothstep(blows[i].w, blows[i].w - 2.5, distance(VERTEX, blows[i].xyz)) * step(0.01, blows[i].w));
	}
	float near = min(distance(middle, blows[0].xyz), distance(middle, blows[1].xyz));
	float t = max(0.0, burst - near * 0.02);
	gone = t;
	if (t > 0.0) {
		vec3 inward = -normalize(vec3(middle.x, 0.0, middle.z));
		vec3 axis = normalize(vec3(chance - 0.5, 0.6, fract(chance * 7.3) - 0.5));
		vec3 speed = inward * mix(1.0, 6.0, fract(chance * 13.7)) + vec3(0.0, mix(0.5, 4.5, fract(chance * 5.1)), 0.0);
		VERTEX = middle + turned(axis, t * mix(2.0, 9.0, chance)) * (VERTEX - middle) * 0.85 + speed * t + vec3(0.0, -5.0 * t * t, 0.0);
		VERTEX.y = max(VERTEX.y, 0.04);
		crack = 1.0;
	}
}

void fragment() {
	float side = min(COLOR.r, min(COLOR.g, COLOR.b));
	// Thin and uneven along the edges, with the glass between them caught by the light here and there.
	float wide = fwidth(side) * mix(0.7, 1.7, UV2.y) + 0.004;
	float edge = (1.0 - smoothstep(0.0, wide, side)) * mix(0.25, 0.9, UV2.x);
	float pane = 0.06 + 0.42 * pow(UV2.y, 3.0) * smoothstep(0.0, 1.0, UV2.x);
	float shard = crack * (edge + pane * mix(1.0, 1.7, step(0.0001, gone))) * (1.0 - smoothstep(0.25, 1.1, gone));
	ALBEDO = crack_color.rgb;
	ALPHA = clamp(shard, 0.0, 1.0);
}
