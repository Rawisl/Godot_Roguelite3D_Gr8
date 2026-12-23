shader_type spatial;
// The Perfect Rhythm beat ring near the commander's hilt: a thin ring facing the camera whose `radius`
// (0 to 1 of the quad) shrinks while the next swing comes due; `flash` lights it up at the beat and when a
// perfect swing takes it. Added to what is behind.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform vec4 ring_color : source_color = vec4(1.0, 0.82, 0.3, 1.0);
uniform float radius = 0.8;
uniform float thickness = 0.06;
uniform float flash = 0.0;
uniform float fade = 1.0;

void vertex() {
	// Face the camera, keeping the node's scale.
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(VERTEX.xy * scale.xy, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ring = exp(-pow((r - radius) / thickness, 2.0));
	float core = exp(-r * r * 30.0) * flash;
	vec3 colour = ring_color.rgb * ring * (1.0 + flash * 2.0) + vec3(1.0) * (ring * flash * 0.8 + core);
	ALBEDO = clamp(colour * fade, vec3(0.0), vec3(4.0));
}
