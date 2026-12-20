shader_type spatial;
// The thin ring Soul Lantern lays on the ground in the last second: a flat quad whose centre is the blast
// centre. outer is the distance of the ring's outer edge from the middle of the quad, as a share of half the
// quad's width, so the effect can put that edge exactly on the blast radius; inner is its inner edge. It
// breathes with game_time and fades with `fade`.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 ring_color : source_color = vec4(0.36, 0.95, 0.78, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outer : hint_range(0.0, 1.0) = 0.95;
uniform float inner : hint_range(0.0, 1.0) = 0.93;
uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform float game_time = 0.0;
// 1 lets the ring breathe, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float soft = 0.004;
	float band = smoothstep(inner - soft, inner, r) * (1.0 - smoothstep(outer - soft, outer, r));
	// A faint glow just inside the edge so the ring reads on bright ground.
	float inside = smoothstep(inner - 0.05, inner, r) * (1.0 - smoothstep(inner, inner + 0.001, r)) * 0.25;
	float breathe = 0.85 + 0.15 * sin(game_time * 6.0) * flicker;
	vec3 colour = ring_color.rgb * (band + inside) + core_color.rgb * band * 0.35;
	ALBEDO = colour * fade * breathe;
	ALPHA = 1.0;
}
