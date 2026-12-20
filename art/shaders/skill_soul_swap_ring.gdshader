shader_type spatial;
// The two flat rings of Soul Swap, one flat quad each, `half_m` metres from the centre to each edge. The rune under
// the soul (`fill` 0 to 1, or -1 when it is not shown) is a thin ring `line_m` wide whose outer edge is exactly
// `ring_m` metres out; its bright arc is the share `fill` of the circle, drained from the top round the circle as the
// soul's time runs out, and a faint full ring and eight short ticks stay under it. The burst of the soul
// (`wave` 0 to 1, or -1 when it is not shown) is a band whose front is `ring_m * wave` out, so at 1 the front is
// exactly on `ring_m`, the radius that hits. `fade` dims everything, game_time comes from the effect so it holds on
// Pause, `flicker` 0 (Reduce flashing) keeps the pulse still and lowers the white.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(0.62, 0.74, 1.0, 1.0);
uniform vec4 accent_color : source_color = vec4(0.62, 0.45, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float ring_m = 0.9;
uniform float half_m = 1.1;
uniform float line_m = 0.07;
uniform float wave_m = 0.5;
uniform float fill : hint_range(-1.0, 1.0) = -1.0;
uniform float wave : hint_range(-1.0, 1.0) = -1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * half_m;
	float d = length(p);
	float inside = ring_m - d;
	float a = 0.0;
	float whiten = 0.0;
	vec3 tint = ring_color.rgb;
	if (fill >= 0.0) {
		float line = smoothstep(-0.01, 0.0, inside) * (1.0 - smoothstep(line_m - 0.01, line_m, inside));
		// Angle from the top, 0 to 1 going round.
		float turn = fract(atan(p.x, -p.y) / 6.2831853 + 0.5);
		float on = 1.0 - step(fill, turn);
		float tick_zone = smoothstep(-0.01, 0.0, inside - line_m * 1.5) * (1.0 - smoothstep(line_m * 3.0 - 0.01, line_m * 3.0, inside));
		float tick = tick_zone * step(0.86, abs(sin(turn * 8.0 * 3.1415927)));
		float pulse = 1.0 + 0.2 * sin(game_time * 3.0) * flicker;
		a = max(line * mix(0.18, 1.0, on) * pulse, tick * 0.55 * on);
		tint = mix(accent_color.rgb, ring_color.rgb, on);
		whiten = on * 0.35;
	}
	if (wave >= 0.0) {
		float front = ring_m * wave;
		float behind = front - d;
		float band = smoothstep(-0.01, 0.0, behind) * (1.0 - smoothstep(0.0, wave_m, behind));
		a = max(a, band * (1.0 - wave * wave));
		whiten = max(whiten, 0.8);
	}
	vec3 col = mix(tint, core_color.rgb, whiten * mix(0.5, 1.0, flicker));
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0) * fade;
}
