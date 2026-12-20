shader_type spatial;
// The paper talismans of Spirit Talisman, one multimesh of quads. Each instance sets, in its custom
// data, x: 0 while it hangs in the fan and 1 in flight, y: a seed that varies the runes. A hanging
// talisman is dimmer (waiting_light); in flight its runes glow. The instance colour tints it and its
// alpha fades it in. game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 paper_color : source_color = vec4(0.91, 0.81, 0.48, 1.0);
uniform vec4 edge_color : source_color = vec4(0.71, 0.54, 0.23, 1.0);
uniform vec4 rune_color : source_color = vec4(0.95, 0.54, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.79, 1.0);
// Brightness of a talisman in the fan, against 1 in flight.
uniform float waiting_light : hint_range(0.0, 1.0) = 0.55;
uniform float game_time = 0.0;
// 1 lets the runes pulse, 0 keeps them still (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 q = UV - 0.5;
	float flying = v_custom.x;
	float seed = v_custom.y;
	float body = (1.0 - smoothstep(0.4, 0.44, abs(q.x))) * (1.0 - smoothstep(0.44, 0.48, abs(q.y)));
	float rim = max(smoothstep(0.3, 0.4, abs(q.x)), smoothstep(0.35, 0.44, abs(q.y)));
	// A spine down the middle and three bars across it; the middle bar comes and goes with the seed.
	float spine = step(abs(q.x), 0.04) * step(abs(q.y), 0.33);
	float bars = step(abs(q.x), 0.19) * (step(abs(q.y - 0.2), 0.025)
			+ step(abs(q.y), 0.025) * step(0.5, fract(seed * 7.0))
			+ step(abs(q.y + 0.2), 0.025));
	float rune = clamp(spine + bars, 0.0, 1.0);
	vec3 colour = mix(paper_color.rgb, edge_color.rgb, rim);
	colour = mix(colour, rune_color.rgb, rune);
	colour *= mix(waiting_light, 1.0, flying);
	float pulse = 0.8 + 0.2 * sin(game_time * 18.0 + seed * TAU) * flicker;
	colour = mix(colour, core_color.rgb, rune * flying * 0.75 * pulse);
	ALBEDO = colour * COLOR.rgb;
	ALPHA = body * COLOR.a;
}
