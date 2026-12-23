// The shock that goes out as the armour bursts: a shell of light seen mostly at its edge.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 1.0;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - facing, 2.5);
	ALBEDO = mix(tint, vec3(1.0), rim * 0.5);
	ALPHA = clamp(rim * 1.3 + 0.05, 0.0, 1.0) * strength;
}
