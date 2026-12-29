shader_type spatial;
// The beam of the Phao Laser card, drawn as a MultiMesh instance of a unit quad: the instance's X axis
// is the beam from muzzle to target, the length of its Y axis the width in metres, and the quad turns
// round the beam to face the camera. INSTANCE_CUSTOM.x is the beam's age from 0 to 1.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.35, 0.12, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.84, 1.0);
// Brightness of the core; lowered by Reduce flashing.
uniform float core_gain = 1.4;

varying float v_age;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	float width = length(MODEL_MATRIX[1].xyz);
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 side = normalize(cross(axis, to_cam) + vec3(0.0001, 0.0, 0.0));
	vec3 world = centre + axis * VERTEX.x + side * VERTEX.y * width;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	v_age = INSTANCE_CUSTOM.x;
}

void fragment() {
	float left = 1.0 - clamp(v_age, 0.0, 1.0);
	float across = abs(UV.y * 2.0 - 1.0);
	// The beam thins out as it goes.
	float core = 1.0 - smoothstep(0.08 * left, 0.24 * left + 0.001, across);
	float glow = pow(max(1.0 - across, 0.0), 2.5);
	float pulse = 0.85 + 0.15 * sin(UV.x * 60.0 - v_age * 40.0);
	ALBEDO = (glow_color.rgb * glow * pulse + core_color.rgb * core * core_gain) * left;
	ALPHA = 1.0;
}
