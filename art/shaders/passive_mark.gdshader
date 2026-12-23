shader_type spatial;
// Small marks of the passive cards (streak steps, spell charges, spirit steps, resonance marks), all from one
// multimesh of quads that face the camera. Each instance sets in its custom data x: the shape (0 diamond, 1 round,
// 2 bar filled to y from the left), y: the bar's fill, z: how lit it is (0 a faint socket, 1 lit, above 1 flashing).
// The instance colour tints it. Added to what is behind, drawn over the world.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(VERTEX.xy * scale.xy, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	int shape = int(v_custom.x + 0.5);
	float lit = v_custom.z;
	float body = 0.0;
	float rim = 0.0;
	if (shape == 0) {
		float d = abs(p.x) + abs(p.y);
		body = 1.0 - smoothstep(0.7, 0.8, d);
		rim = body * smoothstep(0.45, 0.75, d);
	} else if (shape == 1) {
		float r = length(p);
		body = 1.0 - smoothstep(0.7, 0.8, r);
		rim = body * smoothstep(0.45, 0.75, r);
	} else {
		float inside = (1.0 - smoothstep(0.85, 0.95, abs(p.y))) * (1.0 - smoothstep(0.96, 1.0, abs(p.x)));
		float filled = 1.0 - step(v_custom.y * 2.0 - 1.0, p.x);
		body = inside * mix(0.25, 1.0, filled);
		rim = 0.0;
	}
	float on = clamp(lit, 0.0, 1.0);
	vec3 socket = COLOR.rgb * 0.18 * rim;
	vec3 glow = COLOR.rgb * (body * 0.7 + rim * 0.8) + vec3(1.0) * body * max(lit - 1.0, 0.0) * 0.8;
	ALBEDO = clamp(mix(socket, glow, on) * max(lit, 1.0) * COLOR.a, vec3(0.0), vec3(3.0));
}
