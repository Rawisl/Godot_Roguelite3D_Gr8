shader_type spatial;
// The shell of the Phao Trong Truong card: a black ball with a bright violet edge.
render_mode unshaded, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.05, 0.02, 0.12, 1.0);
uniform vec4 edge_color : source_color = vec4(0.72, 0.48, 1.0, 1.0);
uniform float edge_gain = 1.6;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = mix(core_color.rgb, edge_color.rgb * edge_gain, edge);
}
