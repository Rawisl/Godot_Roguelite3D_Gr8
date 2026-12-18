shader_type spatial;
// The Arcane Lance in flight, drawn on a flat plane lying along its path (its front at the plane's +Z end): a bright
// pointed head, a thin shaft behind it and a long trail that fades toward the tail, with streaks running along it.
// fade takes it out at the end of its flight; game_time moves the streaks, so they hold on Pause.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.95, 0.91, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.36, 1.0, 1.0);
// Share of the length taken by the head, and half widths of head and shaft (of the plane's half width).
uniform float head_length = 0.16;
uniform float head_width = 0.55;
uniform float shaft_width = 0.14;
uniform float trail_power = 2.2;
uniform float streak_count = 6.0;
uniform float streak_speed = 2.5;
uniform float intensity = 1.0;
uniform float game_time = 0.0;
uniform float fade = 1.0;

void fragment() {
	float a = UV.y;
	float x = abs((UV.x - 0.5) * 2.0);
	float head_start = 1.0 - head_length;
	float w = a >= head_start ? head_width * (1.0 - (a - head_start) / head_length)
			: mix(shaft_width, head_width, smoothstep(head_start - 0.08, head_start, a));
	w = max(w, 0.001);
	float body = 1.0 - smoothstep(w * 0.55, w, x);
	float stripe = 1.0 - smoothstep(0.0, w * 0.4, x);
	float trail = pow(a, trail_power);
	float streaks = 0.75 + 0.25 * sin((a * streak_count - game_time * streak_speed) * 6.2831853 + x * 9.0);
	float head_glow = smoothstep(head_start - 0.04, 1.0, a);
	float k = body * mix(0.3, 1.0, head_glow) * trail * streaks * intensity * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(stripe * (0.4 + head_glow), 0.0, 1.0)) * k;
	ALPHA = clamp(k, 0.0, 1.0);
}
