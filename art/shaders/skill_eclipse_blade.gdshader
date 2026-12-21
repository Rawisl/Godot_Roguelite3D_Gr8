shader_type spatial;
// The sharp spikes and pieces of Eclipse's blast, one multimesh of quads. The instance's origin is the root of a
// spike, its X axis runs from the root to the tip (its length is the spike's) and the length of its Y axis is the
// width at the root; the quad turns round that axis to face the camera. A straight blade, wide at the root and
// ending in a point, that may break once at an angle. Custom data: x how strongly it shows, y how far the break
// steps aside (-1 to 1, in half widths), z where along the blade it breaks.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform vec4 ring_color : source_color = vec4(1.0, 0.71, 0.18, 1.0);
uniform vec4 flame_color : source_color = vec4(1.0, 0.36, 0.05, 1.0);

varying vec4 v_custom;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	float width = length(MODEL_MATRIX[1].xyz);
	vec3 ahead = normalize(axis + vec3(0.0001, 0.0, 0.0));
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - (root + axis * 0.5);
	vec3 side = normalize(cross(ahead, to_cam) + vec3(0.0001, 0.0, 0.0));
	vec3 world = root + axis * UV.x + side * (UV.y - 0.5) * width * 2.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	float u = UV.x;
	// Across the blade in half widths of the root; the quad is twice that so a break has room.
	float v = (UV.y - 0.5) * 4.0;
	float at = clamp(v_custom.z, 0.2, 0.8);
	float kink = v_custom.y * (u < at ? u / at : 1.0 - (u - at) / (1.0 - at) * 0.4);
	float half_w = pow(clamp(1.0 - u, 0.0, 1.0), 0.9) * smoothstep(0.0, 0.08, u);
	float d = abs(v - kink) / max(half_w, 0.0001);
	float body = 1.0 - smoothstep(0.75, 1.0, d);
	float core = 1.0 - smoothstep(0.15, 0.55, d);
	vec3 col = mix(flame_color.rgb, ring_color.rgb, clamp(1.2 - d, 0.0, 1.0));
	col = mix(col, core_color.rgb, core * (1.0 - u * 0.6));
	ALBEDO = col * body * v_custom.x * 1.25;
	ALPHA = 1.0;
}
