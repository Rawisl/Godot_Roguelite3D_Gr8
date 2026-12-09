shader_type canvas_item;
// Fills the tier letter of a reward card with a top to bottom gradient. top_y and bottom_y are the
// letter's top and baseline in the drawing control's own pixels; the colours are set per tier.

uniform vec4 top_color : source_color = vec4(1.0);
uniform vec4 bottom_color : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float top_y = 0.0;
uniform float bottom_y = 1.0;

varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	float t = clamp((local_y - top_y) / max(bottom_y - top_y, 0.001), 0.0, 1.0);
	vec4 g = mix(top_color, bottom_color, t);
	COLOR = vec4(g.rgb, g.a * COLOR.a);
}
