shader_type spatial;
// Rings on the floor, all drawn on a flat ring mesh (UV.x round, UV.y from the inner edge out), so the empty middle costs nothing.
// - A card's reach that stays: `progress` 0. A thin line at `line_at` with a pattern hanging inwards from it (needles of frost, wisps).
// - A shock wave: `progress` 0 to 1 while its node grows. A hard front with a torn trail behind it, breaking up as it runs out.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 line_color : source_color = vec4(0.8, 0.95, 1.0, 1.0);
uniform vec4 pattern_color : source_color = vec4(0.35, 0.7, 1.0, 1.0);
uniform sampler2D pattern : filter_linear_mipmap, repeat_enable;
uniform vec3 channel = vec3(0.0, 1.0, 0.0);
uniform vec2 tile = vec2(12.0, 0.5);
uniform vec2 drift = vec2(0.01, 0.0);
uniform float line_at : hint_range(0.0, 1.0) = 0.86;
uniform float line_width = 0.03;
uniform float depth : hint_range(0.0, 1.0) = 0.7;
uniform float brightness = 0.5;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

void fragment() {
	float mark = dot(texture(pattern, vec2(UV.x * tile.x + seed, UV.y * tile.y) + drift * game_time).rgb, channel);
	float front = exp(-pow((UV.y - line_at) / line_width, 2.0));
	// Strongest at the line, nothing `depth` further in.
	float behind = clamp(1.0 - (line_at - UV.y) / max(depth, 0.01), 0.0, 1.0) * step(UV.y, line_at);
	float left = 1.0 - progress;
	float torn = smoothstep(progress * 0.9, progress * 0.9 + 0.25, mark + behind * 0.35);
	float glow = mix(mark * behind * behind, torn * behind * behind, step(0.0001, progress));
	float hot = front * mix(1.0, left * left * 1.6, step(0.0001, progress)) * mix(0.6, 1.0, flicker);
	vec3 color = pattern_color.rgb * glow * left + line_color.rgb * hot * (0.55 + 0.45 * mark);
	ALBEDO = clamp(color * brightness, vec3(0.0), vec3(3.0));
}
