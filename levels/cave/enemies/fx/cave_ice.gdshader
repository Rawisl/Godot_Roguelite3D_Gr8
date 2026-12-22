shader_type spatial;
// Faceted ice of the cave monsters' effects: two blues lit from above, with a white glint along the edges.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled;

uniform vec4 deep : source_color = vec4(0.08, 0.34, 0.72, 1.0);
uniform vec4 pale : source_color = vec4(0.72, 0.94, 1.0, 1.0);
uniform float alpha : hint_range(0.0, 1.0) = 0.92;

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 sun = normalize((VIEW_MATRIX * vec4(0.35, 0.8, 0.45, 0.0)).xyz);
	float lit = clamp(abs(dot(normal, sun)), 0.0, 1.0);
	float rim = pow(1.0 - abs(dot(normal, normalize(VIEW))), 2.5);
	ALBEDO = mix(deep.rgb, pale.rgb, lit * lit) + vec3(rim * 0.8);
	ALPHA = clamp(alpha + rim * 0.6, 0.0, 1.0);
}
