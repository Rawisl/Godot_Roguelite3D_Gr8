shader_type spatial;
// The glow drawn out behind a hot piece of iron in flight (IronDebris). Its mesh is a splinter along z, thin at both ends.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform float strength : hint_range(0.0, 2.0) = 0.8;

varying float along;

void vertex() {
	along = VERTEX.z + 0.5;
}

void fragment() {
	float edge = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float hot = along * along * edge;
	ALBEDO = (glow_color.rgb * hot + core_color.rgb * hot * hot) * strength;
	ALPHA = clamp(hot * 1.6, 0.0, 1.0);
}
