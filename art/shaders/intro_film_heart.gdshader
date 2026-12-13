shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// The dim flame in the parents' chests: the same fire as the soul, laid softly over their bodies.

uniform vec3 low : source_color = vec3(0.91, 0.51, 0.19);
uniform vec3 high : source_color = vec3(1.0, 0.73, 0.41);
uniform float strength = 1.0;
uniform float film_time = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 v = vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0;
	float halo = exp(-dot(v, v) * 7.0) * 0.55;
	vec2 p = v * 3.4 + vec2(0.0, 0.35);
	p.x += 0.12 * sin(p.y * 4.0 - film_time * 5.0) * smoothstep(-0.2, 1.2, p.y);
	float width = max(0.42 * (1.0 - smoothstep(-0.1, 1.25, p.y)), 0.001);
	float body = (1.0 - smoothstep(width * 0.25, width, abs(p.x)))
			* (1.0 - smoothstep(0.95, 1.2, p.y)) * step(-0.1, p.y) + (1.0 - smoothstep(0.15, 0.45, length(p - vec2(0.0, -0.1)))) * step(p.y, -0.1);
	ALBEDO = mix(low, high, body);
	ALPHA = clamp(body * 0.8 + halo * 0.55, 0.0, 1.0) * strength;
}
