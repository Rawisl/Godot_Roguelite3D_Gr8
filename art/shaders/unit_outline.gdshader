shader_type spatial;
// Straggler outline: an inverted hull pushed out along the normals and
// drawn as a flat colour behind the model. Set as material_overlay, so one shared material per
// age tier serves every unit and 70 outlined units cost no extra material copies.
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.96, 0.82, 0.25, 1.0);
// Outline width in metres, grown a little with camera distance so it stays visible top-down.
uniform float width = 0.035;
uniform float distance_grow = 0.0015;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	// VERTEX is pushed out before the mesh's scale applies, and a mesh may be authored at any size
	// and scaled to fit (0.005 to 100 in this game), so the scale is held to the usual models'.
	float mesh_scale = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	VERTEX += NORMAL * (width + dist * distance_grow) * clamp(mesh_scale, 0.75, 1.0) / mesh_scale;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
