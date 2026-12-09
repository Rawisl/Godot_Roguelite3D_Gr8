shader_type canvas_item;
// The tutorial's dim with up to two clear rounded holes. hole and hole2 are (x, y, width, height)
// in the control's pixels, hole2 empty when unused; size is the control's size.
uniform vec4 hole = vec4(0.0);
uniform vec4 hole2 = vec4(0.0);
uniform vec2 size = vec2(1920.0, 1080.0);
uniform float radius = 18.0;
uniform float feather = 10.0;
uniform vec4 dim : source_color = vec4(0.05, 0.06, 0.075, 0.74);
// 0..1: the dim fades in and out with it.
uniform float strength = 1.0;

float outside_of(vec4 box, vec2 p) {
	if (box.z <= 0.0) {
		return 1.0;
	}
	vec2 q = abs(p - (box.xy + box.zw * 0.5)) - box.zw * 0.5 + vec2(radius);
	float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	return smoothstep(0.0, feather, edge);
}

void fragment() {
	vec2 p = UV * size;
	COLOR = vec4(dim.rgb, dim.a * strength * outside_of(hole, p) * outside_of(hole2, p));
}
