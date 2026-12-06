shader_type spatial;
// Black shape of the impact frame, drawn over everything. Nothing below floor_y (world height) is
// drawn, so a sword driven into the floor shows only the part that sticks out of it.
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;

uniform vec4 shape_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// World height of the floor under the shape; far below by default, so nothing is cut.
uniform float floor_y = -10000.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (world_pos.y < floor_y) {
		discard;
	}
	ALBEDO = shape_color.rgb;
	ALPHA = shape_color.a;
}
