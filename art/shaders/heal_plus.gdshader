shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Billboarded green plus for the potion: a bright core with a soft darker edge.

uniform vec4 color : source_color = vec4(0.55, 1.0, 0.3, 1.0);
uniform vec4 edge_color : source_color = vec4(0.1, 0.45, 0.1, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
}

float plus_sdf(vec2 p, float arm, float half_w) {
	p = abs(p);
	vec2 a = max(p - vec2(arm, half_w), 0.0);
	vec2 b = max(p - vec2(half_w, arm), 0.0);
	return min(length(a), length(b));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = plus_sdf(p, 0.72, 0.22);
	float core = 1.0 - smoothstep(0.0, 0.04, d);
	float edge = 1.0 - smoothstep(0.1, 0.16, d);
	ALBEDO = mix(edge_color.rgb, color.rgb * 1.4, core);
	ALPHA = edge * fade;
}
