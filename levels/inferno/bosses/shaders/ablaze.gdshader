shader_type spatial;
// Fire over whoever burns.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float lick = 0.5 + 0.5 * sin(at.y * 14.0 - TIME * 16.0 + sin(at.x * 11.0 + TIME * 7.0) * 1.8);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = mix(vec3(1.0, 0.2, 0.02), vec3(1.0, 0.7, 0.2), lick);
	ALPHA = 0.2 + 0.35 * lick + 0.4 * rim;
}
