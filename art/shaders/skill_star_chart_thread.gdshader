shader_type spatial;
// The lines of Star Chart: a ribbon along the ground that the effect rebuilds each frame from the commander through
// every star and back. UV.x runs across the ribbon (0 to 1), UV.y is the metres along the whole path. The ribbon is
// brightest down its middle. After the burst `break_t` (0 to 1) takes the line away piece by piece: every piece of
// `piece_m` metres has its own moment to go. game_time comes from the effect, so it holds on Pause; `flicker` 0
// (Reduce flashing) keeps the pulse still.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 thread_color : source_color = vec4(0.42, 0.62, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform float alpha_scale : hint_range(0.0, 1.0) = 0.85;
uniform float piece_m : hint_range(0.2, 3.0) = 0.7;
uniform float break_t : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
// Metres along the path where a wave of light stands after the burst; negative none.
uniform float wave_m = -10.0;
uniform float flicker = 1.0;

void fragment() {
	float middle = 1.0 - abs(UV.x * 2.0 - 1.0);
	float piece = floor(UV.y / piece_m);
	float h = fract(sin(piece * 12.9898 + 7.1) * 43758.5453);
	float gone = smoothstep(h * 0.7, h * 0.7 + 0.3, break_t);
	float pulse = 1.0 + 0.12 * sin(game_time * 9.0 + UV.y * 3.0) * flicker;
	vec3 col = mix(thread_color.rgb, core_color.rgb * mix(0.8, 1.0, flicker), pow(middle, 3.0) * 0.7);
	float wave = exp(-pow((UV.y - wave_m) / 0.9, 2.0));
	col = mix(col, core_color.rgb, wave);
	ALBEDO = col * pulse * (1.0 + wave);
	ALPHA = clamp(pow(middle, 1.2) * alpha_scale * (1.0 - gone) * fade, 0.0, 1.0);
}
