shader_type spatial;
// The ground of Eclipse: one flat quad whose centre is the caster. It draws the sharp ring of light, the
// soft dark disc inside it and, while the ring is shut, the small eclipse under the feet, so the whole
// effect costs one transparent layer. `edge` is the distance of the ring's outer edge from the middle, as
// a share of half the quad's width, so the effect can put it exactly on the radius that hits. `dim` is the
// darkness of the ground inside the ring (never above the quarter it is set to) and `eclipse` is how much of
// the small eclipse shows; `eclipse_size` is its radius in the same units as edge. `fade` dims everything.
// game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(0.96, 0.74, 0.27, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform vec4 dark_color : source_color = vec4(0.08, 0.03, 0.14, 1.0);
uniform float edge : hint_range(0.0, 1.0) = 0.9;
// Width of the ring, as a share of half the quad's width, measured inwards from edge.
uniform float band : hint_range(0.0, 0.2) = 0.012;
// How far the faint light spreads inside the ring, in the same units.
uniform float glow_width : hint_range(0.0, 0.5) = 0.06;
uniform float dim : hint_range(0.0, 1.0) = 0.0;
uniform float eclipse : hint_range(0.0, 1.0) = 0.0;
uniform float eclipse_size : hint_range(0.0, 0.5) = 0.1;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
// 1 lets the light shimmer, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

// Puts a colour of opacity a_over on top of one of opacity a_under; xyz is the colour, w the opacity.
vec4 over(vec4 under, vec4 top) {
	float a = top.w + under.w * (1.0 - top.w);
	vec3 c = (top.rgb * top.w + under.rgb * under.w * (1.0 - top.w)) / max(a, 0.0001);
	return vec4(c, a);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float soft = 0.003;
	vec4 col = vec4(dark_color.rgb, 0.0);
	// The dark disc: even inside the ring, soft at its edge.
	float inside = 1.0 - smoothstep(edge - 0.03, edge, r);
	col = vec4(dark_color.rgb, dim * inside);
	if (edge > 0.01) {
		float shimmer = 1.0 + 0.08 * sin(game_time * 18.0) * flicker;
		float inner = edge - band;
		// Light spreading inward from the ring.
		float glow = (1.0 - smoothstep(0.0, glow_width, inner - r)) * step(r, inner) * 0.3;
		col = over(col, vec4(ring_color.rgb, glow));
		// The ring: its outer edge is exactly at edge.
		float line = smoothstep(inner - soft, inner, r) * (1.0 - smoothstep(edge - soft, edge, r));
		col = over(col, vec4(ring_color.rgb, line));
		float centre = smoothstep(inner + band * 0.25, edge - band * 0.5, r) * (1.0 - smoothstep(edge - band * 0.5, edge, r));
		col = over(col, vec4(core_color.rgb * shimmer, centre * line));
	}
	if (eclipse > 0.0) {
		float disc = 1.0 - smoothstep(eclipse_size - soft, eclipse_size, r);
		float corona = smoothstep(eclipse_size * 0.8, eclipse_size, r) * (1.0 - smoothstep(eclipse_size, eclipse_size * 1.25, r));
		float halo = (1.0 - smoothstep(eclipse_size, eclipse_size * 1.9, r)) * step(eclipse_size, r) * 0.35;
		col = over(col, vec4(ring_color.rgb, halo * eclipse));
		col = over(col, vec4(dark_color.rgb, disc * eclipse));
		col = over(col, vec4(core_color.rgb, corona * eclipse));
	}
	ALBEDO = col.rgb;
	ALPHA = col.w * fade;
}
