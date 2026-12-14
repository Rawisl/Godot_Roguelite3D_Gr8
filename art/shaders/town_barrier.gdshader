shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// The red wall across the Fortress gateway, after Minecraft's world border: a see-through sheet with
// diagonal stripes that slide, brighter along its edges.

uniform vec3 color : source_color = vec3(1.0, 0.12, 0.08);
// Metres of the quad, so the stripes keep their width at any size.
uniform vec2 size = vec2(3.5, 3.8);
uniform float stripe_width = 0.55;
uniform float speed = 0.35;
uniform float fill_alpha = 0.18;
uniform float stripe_alpha = 0.55;
uniform float edge_width = 0.09;

void fragment() {
	vec2 point = UV * size;
	float wave = fract((point.x + point.y) / stripe_width - TIME * speed);
	float soft = fwidth(wave);
	float stripe = smoothstep(0.5 - soft, 0.5 + soft, wave) * (1.0 - smoothstep(1.0 - soft, 1.0, wave));
	vec2 to_edge = min(point, size - point);
	float edge = 1.0 - smoothstep(edge_width * 0.5, edge_width, min(to_edge.x, to_edge.y));
	float pulse = 0.85 + 0.15 * sin(TIME * 3.0);
	ALBEDO = mix(color, vec3(1.0, 0.55, 0.45), edge);
	ALPHA = max(mix(fill_alpha, stripe_alpha, stripe) * pulse, edge * 0.9);
}
