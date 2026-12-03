shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A column of light standing on the summoning circle, so the lane of the next wave shows from
// far away in the third-person view. Brightest at the foot, fading to nothing at the top.

uniform vec4 color : source_color = vec4(0.62, 0.36, 1.0, 1.0);
uniform float glow : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float height = 1.0 - UV.y;
	float fade = pow(1.0 - height, 1.6);
	// Streaks rising up the column.
	float streak = 0.6 + 0.4 * sin(UV.x * 6.2831 * 7.0 + sin(UV.x * 31.0) * 2.0)
			* sin((height - TIME * 0.6) * 18.0);
	// Thinner at the silhouette, so the column reads as round.
	float rim = pow(abs(dot(NORMAL, VIEW)), 0.8);
	float alpha = fade * streak * rim * 0.8 * glow;
	ALBEDO = color.rgb * 1.6;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
