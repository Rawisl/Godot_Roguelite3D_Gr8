shader_type spatial;
render_mode specular_disabled;
// The arena's ground for the Switch: arena_ground.gdshader painted into two pictures beforehand
// (tools/switch/bake_arena_ground.gd). near is what the top-down camera sees, far all of it, coarser.
uniform sampler2D near_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D far_map : source_color, filter_linear_mipmap, repeat_disable;
// Metres on the ground: x, z, width, depth.
uniform vec4 near_area = vec4(-80.0, -37.0, 148.0, 74.0);
uniform vec4 far_area = vec4(-230.0, -145.0, 460.0, 290.0);

varying vec2 ground_position;

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = (ground_position - near_area.xy) / near_area.zw;
	bool inside = all(greaterThan(uv, vec2(0.0))) && all(lessThan(uv, vec2(1.0)));
	vec3 close = texture(near_map, uv).rgb;
	ALBEDO = inside ? close : texture(far_map, (ground_position - far_area.xy) / far_area.zw).rgb;
	ROUGHNESS = 1.0;
}
