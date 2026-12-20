shader_type spatial;
// The thin thread of light Star Shower draws on the ground between the marks, in the order they were made. It is a
// ribbon built by the effect: UV.x runs across the ribbon (0 to 1), the vertex colour alpha is how much of the
// segment is left (the effect dims a segment as the mark it ends at goes out). The ribbon is brightest down its
// middle. game_time comes from the effect, so it holds on Pause; `flicker` 0 (Reduce flashing) keeps it still.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 thread_color : source_color = vec4(1.0, 0.82, 0.34, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha_scale : hint_range(0.0, 1.0) = 0.75;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

void fragment() {
	float middle = 1.0 - abs(UV.x * 2.0 - 1.0);
	float pulse = 1.0 + 0.12 * sin(game_time * 9.0 + UV.y * 6.0) * flicker;
	vec3 col = mix(thread_color.rgb, core_color.rgb, pow(middle, 3.0) * 0.6);
	ALBEDO = col * pulse;
	ALPHA = clamp(pow(middle, 1.4) * alpha_scale * COLOR.a, 0.0, 1.0);
}
