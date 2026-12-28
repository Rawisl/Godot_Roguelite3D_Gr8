shader_type spatial;
// The fallen knights' embers, brightest round the edges of them.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = vec3(1.0, 0.36, 0.08);
	ALPHA = rim * (0.6 + 0.2 * sin(TIME * 5.0));
}
