shader_type spatial;
// The channel bar over a demon: a quad that faces the camera, filling from the left with progress.
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 fill_color : source_color = vec4(0.95, 0.35, 1.0, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.02, 0.08, 0.85);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 border = vec2(0.03, 0.18);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 inner = (UV - border) / (1.0 - 2.0 * border);
	bool in_bar = all(greaterThanEqual(inner, vec2(0.0))) && all(lessThanEqual(inner, vec2(1.0)));
	vec4 c = in_bar && inner.x <= progress ? fill_color : back_color;
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
