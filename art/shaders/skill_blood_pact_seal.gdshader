shader_type spatial;
// The seal Blood Pact draws on the ground in its wind-up: a flat quad whose centre is the caster. The outer
// ring sits at `edge`, a share of half the quad's width, so the effect can put it exactly on the burst
// radius at the start and close it in on the feet. Inside it turn an inner ring, ticks and a dark fill; as
// `closing` (0 at the start, 1 when shut) grows a small gold core lights in the middle. `fade` dims the
// whole seal. game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 dark_color : source_color = vec4(0.07, 0.03, 0.12, 1.0);
uniform vec4 plum_color : source_color = vec4(0.43, 0.16, 0.49, 1.0);
uniform vec4 rim_color : source_color = vec4(0.91, 0.72, 0.29, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.91, 0.66, 1.0);
uniform float edge : hint_range(0.0, 1.0) = 0.9;
// Width of the outer ring, as a share of half the quad's width.
uniform float band : hint_range(0.0, 0.2) = 0.025;
uniform float closing : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.4;
uniform int tick_count = 12;
uniform float game_time = 0.0;
// 1 lets the core pulse, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float rr = r / max(edge, 0.001);
	float soft = 0.004;
	float inside = 1.0 - smoothstep(edge - soft, edge, r);
	float outer = smoothstep(edge - band - soft, edge - band, r) * inside;
	float inner = smoothstep(0.62, 0.635, rr) * (1.0 - smoothstep(0.65, 0.665, rr)) * inside;
	float angle = atan(p.y, p.x) + game_time * 0.6;
	float tick_cell = fract(angle / TAU * float(tick_count));
	float ticks = step(abs(tick_cell - 0.5), 0.07) * smoothstep(0.7, 0.72, rr) * (1.0 - smoothstep(0.9, 0.92, rr)) * inside;
	float spokes = step(abs(fract(angle / TAU * 6.0) - 0.5), 0.02) * (1.0 - smoothstep(0.15, 0.17, rr))
			* smoothstep(0.0, 0.01, rr) * inside;
	float pulse = 0.85 + 0.15 * sin(game_time * 14.0) * flicker;
	float core = (1.0 - smoothstep(0.0, 0.5, rr)) * closing * pulse * inside;
	vec3 colour = dark_color.rgb;
	colour = mix(colour, plum_color.rgb, clamp(inner + ticks + spokes, 0.0, 1.0));
	colour = mix(colour, rim_color.rgb, outer);
	colour = mix(colour, core_color.rgb, clamp(core, 0.0, 1.0));
	float alpha = inside * fill_alpha * (1.0 - 0.5 * smoothstep(0.0, 1.0, 1.0 - rr));
	alpha = max(alpha, clamp(outer + inner + ticks + spokes, 0.0, 1.0) * inside);
	alpha = max(alpha, clamp(core, 0.0, 1.0));
	ALBEDO = colour;
	ALPHA = alpha * fade;
}
