shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// A strand of the spiders' silk. The mesh is a straight tube one unit long on x; the node scales it on x
// only, so the sag, the twist and the tube's own thickness stay in metres.
// UV2.x: the strand's place round the twist. UV2.y: how loose it hangs.
uniform float span = 4.0;
uniform float grow = 1.0;
uniform float heat = 1.0;

varying float metres;
varying float along;
varying float phase;

void vertex() {
	along = VERTEX.x + 0.5;
	metres = along * span;
	phase = UV2.x;
	float belly = 1.0 - pow(2.0 * along - 1.0, 2.0);
	float turn = UV2.x + metres * 2.4;
	float wide = mix(0.075, 0.13, UV2.y) * belly;
	float shiver = sin(metres * 3.1 + TIME * 4.0 + UV2.x * 3.0) * 0.025 * belly;
	VERTEX.y = VERTEX.y * 1.0 - (0.14 + 0.24 * UV2.y) * belly + sin(turn) * wide + shiver;
	VERTEX.z = VERTEX.z * 1.0 + cos(turn) * wide;
}

void fragment() {
	if (along > grow) {
		discard;
	}
	float vein = 0.5 + 0.5 * sin(metres * 11.0 + phase * 4.0);
	float drop = pow(0.5 + 0.5 * sin(metres * 4.2 - TIME * 6.0 + phase * 1.7), 8.0);
	vec3 silk = mix(vec3(0.5, 0.015, 0.01), vec3(0.95, 0.16, 0.02), vein);
	silk = mix(silk, vec3(1.0, 0.8, 0.28), drop);
	ALBEDO = mix(vec3(0.34, 0.05, 0.04), silk, heat);
}
