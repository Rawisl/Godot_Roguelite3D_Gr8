shader_type spatial;
// The faint band Spirit Line lays on the ground: one flat quad exactly as long as the distance between the posts
// and as wide as the line that hits (UV.x runs along the line from the fox's post, UV.y across it), so its outer
// edge is the edge of the hit. A pale line marks each long edge, a soft deep blue fills the inside and small
// runes run along the middle towards the far post. `width_m` is the width of the quad in metres, so the marks
// keep their size; `fade` dims it; game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 band_color : source_color = vec4(0.05, 0.14, 0.32, 1.0);
uniform vec4 edge_color : source_color = vec4(0.2, 0.75, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
// Opacity of the fill, 0 to 1.
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.2;
// Width of each edge line in metres.
uniform float edge_m = 0.06;
uniform float width_m = 3.0;
uniform float length_m = 8.0;
// Runes a metre along the line, their height in metres and the metres a second they run.
uniform float rune_density = 1.6;
uniform float rune_m = 0.34;
uniform float rune_speed = 1.6;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float edge_u = edge_m / (width_m * 0.5);
	float line = smoothstep(1.0 - edge_u - 0.01, 1.0 - edge_u, across);
	float run = (UV.x * length_m - game_time * rune_speed) * rune_density;
	float cell = fract(run);
	float id = floor(run);
	float v = (UV.y - 0.5) * width_m / rune_m + 0.5;
	float in_rune = step(0.0, v) * step(v, 1.0) * step(0.2, cell) * step(cell, 0.75);
	float stem = step(abs(cell - 0.35 - 0.2 * hash(id)), 0.05);
	float bar = step(abs(v - 0.2 - 0.6 * hash(id + 5.0)), 0.07) + step(abs(v - 0.55), 0.06) * step(0.5, hash(id + 9.0));
	float rune = clamp(stem + bar, 0.0, 1.0) * in_rune;
	float drawn = 1.0 - smoothstep(grow - 0.01, grow, UV.x);
	float shimmer = 1.0 + 0.1 * sin(game_time * 16.0) * flicker;
	vec3 col = band_color.rgb;
	col = mix(col, edge_color.rgb * shimmer, line);
	col = mix(col, mix(edge_color.rgb, core_color.rgb, 0.4), rune);
	float alpha = max(fill_alpha * (0.6 + 0.4 * across), line * 0.85);
	alpha = max(alpha, rune * 0.55);
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0) * drawn * fade;
}
