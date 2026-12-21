shader_type spatial;
// The falling stars of Star Shower: a long flat-faced diamond whose head sits at the mesh origin and whose tail runs
// along +Y (the mesh is one unit long, an instance's scale gives its length). The colour runs from a white core at the
// head through star gold to night blue at the tail while the opacity thins out along the tail, so a star reads as a
// bright point trailing a streak. Each flat face gets its own tone (the face normal comes from screen derivatives).
// game_time comes from the effect, so it holds on Pause; `flicker` 0 (Reduce flashing) keeps the shimmer still and
// lowers the core.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 star_color : source_color = vec4(1.0, 0.82, 0.34, 1.0);
uniform vec4 night_color : source_color = vec4(0.1, 0.16, 0.42, 1.0);
// Opacity at the head and at the end of the tail.
uniform float head_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float tail_alpha : hint_range(0.0, 1.0) = 0.05;
// Share of the length (from the head) that is still white.
uniform float core_share : hint_range(0.0, 1.0) = 0.16;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

varying float v_along;

void vertex() {
	v_along = clamp(VERTEX.y, 0.0, 1.0);
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float facet = abs(dot(face, normalize(vec3(0.4, 0.2, 0.9))));
	float shimmer = 1.0 + 0.1 * sin(game_time * 22.0 + v_along * 9.0) * flicker;
	vec3 col = mix(star_color.rgb, night_color.rgb, smoothstep(0.15, 1.0, v_along));
	col *= (0.75 + 0.4 * facet) * shimmer;
	float core = 1.0 - smoothstep(0.0, max(core_share, 0.001), v_along);
	col = mix(col, core_color.rgb * mix(0.75, 1.0, flicker), core);
	ALBEDO = col;
	ALPHA = clamp(mix(head_alpha, tail_alpha, pow(v_along, 0.8)), 0.0, 1.0) * fade;
}
