shader_type spatial;
// The ring of the duel: two steady lines and one light that runs round between them. Laid on a 1 x 1 plane scaled to its
// reach.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.75, 0.2, 0.9);
uniform vec4 fill_color : source_color = vec4(1.0, 0.6, 0.15, 0.05);
uniform vec4 runner_color : source_color = vec4(1.0, 0.96, 0.8, 1.0);
uniform float line_width : hint_range(0.002, 0.1) = 0.014;
// Of the radius: where the inner line runs.
uniform float inner : hint_range(0.5, 0.95) = 0.91;
// Share of the round the light's tail takes.
uniform float runner_tail : hint_range(0.02, 0.5) = 0.16;
// Set by the script: rounds the light has made.
uniform float turn = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float outer_line = 1.0 - smoothstep(line_width * 0.6, line_width, abs(r - 0.98));
	float inner_line = 1.0 - smoothstep(line_width * 0.4, line_width * 0.7, abs(r - inner));
	float behind = fract(turn - atan(p.y, p.x) / 6.2831853);
	float between = step(inner, r) * step(r, 0.98);
	float runner = (1.0 - smoothstep(0.0, runner_tail, behind)) * between;
	float line = max(outer_line, inner_line);
	vec4 c = mix(fill_color, rim_color, line);
	c = mix(c, runner_color, runner * 0.85);
	ALBEDO = c.rgb;
	ALPHA = c.a * (1.0 - smoothstep(0.985, 1.0, r));
}
