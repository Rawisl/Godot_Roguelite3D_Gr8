shader_type spatial;
// The streak a fast runner leaves, on a flat ribbon laid along the path. UV.x runs across the ribbon,
// UV.y is the age of that stretch: 0 where it was just laid, 1 where it is about to be gone.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.92, 1.0, 0.95, 1.0);
uniform vec4 glow_color : source_color = vec4(0.5, 0.9, 0.75, 1.0);
// Thin bright lines drawn along the ribbon, as speed lines.
uniform float line_count = 5.0;
uniform float fade = 1.0;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float age = UV.y;
	float edge = pow(1.0 - abs(x), 1.6);
	float lines = pow(0.5 + 0.5 * cos(x * line_count * 3.14159265), 6.0);
	float life = pow(1.0 - age, 1.5);
	float a = (edge * 0.5 + lines * edge * 0.6) * life * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, lines * 0.7 + (1.0 - age) * 0.3) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
