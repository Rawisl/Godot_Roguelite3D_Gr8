shader_type spatial;
// The red air round a beam from the ground, over the same rod grown thicker, torn along its way.
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float fade = 1.0;
uniform float reach = 10.0;
uniform float grow = 0.5;
void vertex() { VERTEX.xz += normalize(NORMAL.xz) * grow; }  // across only: the rod is stretched along its way
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grain = texture(noise_map, vec2(UV.x * 3.0, UV.y * reach * 0.09 + TIME * 5.0)).r;
	ALBEDO = vec3(0.95, 0.03, 0.02) * facing * facing * (0.25 + grain * 0.7) * fade;
}
