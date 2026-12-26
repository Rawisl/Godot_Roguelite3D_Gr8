shader_type spatial;
// A crescent of cut air: the riposte, the bite of the ghost fox and the great crescent of the Guard Breaker. Drawn on an arc (UV.x along
// it, UV.y from its inner edge to the outer). `head` runs along the arc as the blade does; what is behind it by more than `tail` has
// gone. The outer edge is a hard white line, threads of silk run in behind it. `progress` tears it up at the end.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 edge_color : source_color = vec4(1.0, 0.98, 0.85, 1.0);
uniform vec4 body_color : source_color = vec4(1.0, 0.75, 0.25, 1.0);
uniform vec4 deep_color : source_color = vec4(0.7, 0.25, 0.03, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform float head = 1.2;
uniform float tail = 3.0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.95;
uniform float run = 1.6;
uniform float seed = 0.0;
uniform float game_time = 0.0;

void fragment() {
	float silk = texture(matter, vec2(UV.x * 1.5 - game_time * run + seed, UV.y * 0.9)).b;
	float torn = texture(matter, vec2(UV.x * 2.0 + seed, UV.y * 0.8 - game_time * 0.4)).r;
	// Pointed at both ends: the crescent is as thick as the arc allows only in its middle.
	float thick = pow(max(sin(clamp(UV.x, 0.0, 1.0) * PI), 0.0), 0.65);
	float in_at = 1.0 - (1.0 - UV.y) / max(thick, 0.001);
	float drawn = smoothstep(0.0, 0.05, head - UV.x) * (1.0 - smoothstep(tail * 0.4, tail, head - UV.x));
	float body = smoothstep(0.0, 0.75, in_at + silk * 0.35 - 0.1);
	float left = smoothstep(progress, progress + 0.2, torn * 0.8 + in_at * 0.35 + 0.02);
	float edge = smoothstep(0.8, 0.9, in_at);
	vec3 color = mix(deep_color.rgb, body_color.rgb, clamp(in_at * 1.1 + silk * 0.4, 0.0, 1.0));
	color = mix(color, edge_color.rgb, clamp(edge + silk * in_at * 0.45, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = clamp(step(0.0, in_at) * drawn * left * max(body * 0.85, edge) * opacity, 0.0, 1.0);
}
