shader_type spatial;
// Black look of a ghost sword in an impact frame: the same sword outline as skill_ghost_sword,
// solid black, drawn over the impact frame's white screen (no depth test, high render priority
// on the material). SkillAreaFx copies the shape values of each sword onto it. Without a depth
// test the part of a sword stuck in the floor would show, so nothing below floor_y is drawn.
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled, depth_draw_never, blend_mix;

#include "res://art/shaders/skill_sword_shape.gdshaderinc"

uniform vec4 ink_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// World height of the floor the sword stands in.
uniform float floor_y = -100000.0;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float inside = 1.0 - smoothstep(-0.005, 0.005, sword_shape(UV));
	inside *= step(floor_y, world_y);
	ALBEDO = ink_color.rgb;
	ALPHA = inside * ink_color.a;
}
