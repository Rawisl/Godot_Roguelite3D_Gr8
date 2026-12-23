shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The list of cards lying on a board seen from the side: to_list turns a point of the screen into the point
// of the picture that is seen there, so far parts of the board are smaller, as in the room.

uniform sampler2D list : filter_linear, repeat_disable;
uniform mat3 to_list;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 on_list = to_list * vec3(at, 1.0);
	COLOR = texture(list, on_list.xy / on_list.z);
}
