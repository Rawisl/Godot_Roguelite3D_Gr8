shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light around the figure at the end, always facing the camera.

uniform vec3 color : source_color = vec3(0.80, 0.90, 1.0);
uniform float strength = 1.0;
uniform float film_time = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 v = UV * 2.0 - 1.0;
	float far = dot(v * vec2(1.5, 1.0), v * vec2(1.5, 1.0));
	ALBEDO = color * (exp(-far * 7.0) * 0.26 + exp(-far * 2.6) * 0.07) * (0.94 + 0.06 * sin(film_time * 3.0)) * strength * smoothstep(1.0, 0.6, length(v));
}
