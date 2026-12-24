shader_type spatial;
// A blade of force low over the ground (DemonWave): a crescent whose bright edge leads toward +Z, with a dark tail behind.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Set by the script: metres it has run, and 1 to 0 as it thins out.
uniform float run = 0.0;
uniform float fade = 1.0;

void fragment() {
	// +y is the way it runs.
	vec2 p = vec2(UV.x * 2.0 - 1.0, UV.y * 2.0 - 1.0);
	float front = 0.9 - 0.75 * p.x * p.x;
	float wide = 0.34 * sqrt(max(1.0 - p.x * p.x, 0.0));
	float back = front - p.y;
	float within = smoothstep(0.0, 0.03, back);
	float blade = within * (1.0 - smoothstep(wide * 0.75, wide + 0.001, back));
	float hot = within * (1.0 - smoothstep(0.0, wide * 0.5 + 0.001, back));
	// Dark streaks torn off behind it.
	float streak = 0.5 + 0.5 * sin(p.x * 23.0 + sin(p.y * 5.0 + run * 4.0));
	float trail = within * (1.0 - smoothstep(wide, wide + 0.95, back)) * (1.0 - abs(p.x)) * mix(0.35, 0.85, streak);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, blade);
	ALBEDO = mix(color, core_color.rgb, hot);
	ALPHA = max(blade, trail) * fade;
}
