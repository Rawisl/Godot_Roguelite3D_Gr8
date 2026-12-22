shader_type spatial;
// A boss's crystals, chains and iron, all in one material: the colour is in the vertices, and their
// alpha is how much of it glows.

uniform float glow = 0.55;

void fragment() {
	vec3 tone = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = tone;
	ROUGHNESS = 0.55;
	EMISSION = tone * glow * COLOR.a;
}
