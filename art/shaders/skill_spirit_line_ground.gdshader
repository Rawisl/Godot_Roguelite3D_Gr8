shader_type spatial;
// The faint band Spirit Line lays on the ground: one flat quad exactly as long as the distance between the posts
// and as wide as the line that hits (UV.x runs along the line from the fox's post, UV.y across it), so its outer
// edge is the edge of the hit. A pale line marks each long edge, a soft deep green fills the inside and a few
// dashes run along it towards the far post. `width_m` is the width of the quad in metres, so the edge lines keep
// their size; `fade` dims it; game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 band_color : source_color = vec4(0.04, 0.24, 0.17, 1.0);
uniform vec4 edge_color : source_color = vec4(0.25, 0.85, 0.6, 1.0);
uniform vec4 core_color : source_color = vec4(0.9, 1.0, 0.95, 1.0);
// Opacity of the fill, 0 to 1.
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.3;
// Width of each edge line in metres.
uniform float edge_m = 0.05;
uniform float width_m = 0.8;
uniform float length_m = 8.0;
uniform float dash_density = 1.4;
uniform float dash_speed = 3.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float edge_u = edge_m / (width_m * 0.5);
	float line = smoothstep(1.0 - edge_u - 0.01, 1.0 - edge_u, across);
	float phase = UV.x * length_m * dash_density - game_time * dash_speed;
	float dash = smoothstep(0.6, 0.9, fract(phase)) * (1.0 - smoothstep(0.9, 1.0, fract(phase))) * (1.0 - across);
	float drawn = 1.0 - smoothstep(grow - 0.01, grow, UV.x);
	float shimmer = 1.0 + 0.1 * sin(game_time * 16.0) * flicker;
	vec3 col = band_color.rgb;
	col = mix(col, edge_color.rgb * shimmer, line);
	col = mix(col, core_color.rgb, dash * 0.4);
	float alpha = max(fill_alpha, line * 0.85) + dash * 0.15;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0) * drawn * fade;
}
