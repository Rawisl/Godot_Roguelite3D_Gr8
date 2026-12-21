shader_type spatial;
// The ground of Eclipse: one flat quad whose centre is the caster. It draws the sharp ring of light, a black
// rim just inside it, the flames of a corona licking outward, bright arcs running round it, the soft dark disc
// inside and, while it closes, thin rays running in from the ring to the middle; while the ring is shut, the
// small eclipse under the feet. `edge` is the distance of the ring's outer edge from the middle, as a share of
// half the quad's width, so the effect can put it exactly on the radius that hits (the corona is only light and
// flickers past it). `closing` (0 to 1) makes the ring and its rays brighter as it is pressed in. `dim` is the
// darkness of the ground inside the ring and `eclipse` is how much of the small eclipse shows; `eclipse_size`
// is its radius in the same units as edge. `fade` dims everything. game_time comes from the effect, so it
// holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(1.0, 0.66, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform vec4 flame_color : source_color = vec4(1.0, 0.36, 0.05, 1.0);
uniform vec4 dark_color : source_color = vec4(0.08, 0.03, 0.14, 1.0);
uniform float edge : hint_range(0.0, 1.0) = 0.9;
// Width of the ring, as a share of half the quad's width, measured inwards from edge.
uniform float band : hint_range(0.0, 0.2) = 0.016;
// How far the faint light spreads inside the ring, in the same units.
uniform float glow_width : hint_range(0.0, 0.5) = 0.08;
// How far the corona reaches past the ring.
uniform float corona_width : hint_range(0.0, 0.2) = 0.05;
uniform float closing : hint_range(0.0, 1.0) = 0.0;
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

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// Noise round the circle that has no seam: `count` points in a turn.
float ring_noise(float turn, float count) {
	float x = fract(turn) * count;
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(mod(i + 1.0, count)), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x + 0.00001) / TAU;
	float soft = 0.003;
	// The dark disc: even inside the ring, soft at its edge.
	float inside = 1.0 - smoothstep(edge - 0.03, edge, r);
	vec4 col = vec4(dark_color.rgb, dim * inside);
	if (edge > 0.01) {
		float shimmer = 1.0 + 0.08 * sin(game_time * 18.0) * flicker;
		float inner = edge - band;
		// Rays running in from the ring while it is pressed shut.
		float id = floor(fract(turn) * 48.0);
		float ray = 1.0 - smoothstep(0.08, 0.3, abs(fract(turn * 48.0) - 0.5));
		float travel = pow(fract(r / max(edge, 0.001) + game_time * 2.2 + hash(id)), 4.0);
		float rays = ray * travel * step(r, inner) * smoothstep(0.0, edge, r) * closing * step(0.45, hash(id + 3.0));
		col = over(col, vec4(ring_color.rgb, rays * 0.8));
		// The black rim of the eclipse, just inside the light.
		float rim = smoothstep(inner - band * 2.5, inner - band * 0.5, r) * (1.0 - smoothstep(inner - soft, inner, r));
		col = over(col, vec4(dark_color.rgb, rim * 0.75));
		// Light spreading inward from the ring.
		float glow = (1.0 - smoothstep(0.0, glow_width, inner - r)) * step(r, inner) * (0.18 + 0.25 * closing);
		col = over(col, vec4(ring_color.rgb, glow));
		// The corona: tongues of fire outward, turning.
		float tongue = ring_noise(turn + game_time * 0.05, 40.0) * 0.6 + ring_noise(turn - game_time * 0.09, 90.0) * 0.4;
		float tug = 0.65 + 0.6 * pow(ring_noise(turn, 16.0) * 0.5 + 0.5 * abs(sin(game_time * 4.0 + turn * TAU * 5.0)), 2.0);
		float reach = corona_width * (0.25 + tongue * mix(0.7, 1.0, flicker)) * (0.7 + 0.6 * closing) * tug;
		float corona = step(edge - soft, r) * (1.0 - clamp((r - edge) / max(reach, 0.001), 0.0, 1.0));
		col = over(col, vec4(mix(flame_color.rgb, ring_color.rgb, corona), corona * corona * 0.9));
		// The ring: its outer edge is exactly at edge.
		float line = smoothstep(inner - soft, inner, r) * (1.0 - smoothstep(edge - soft, edge, r));
		col = over(col, vec4(ring_color.rgb, line));
		float centre = smoothstep(inner + band * 0.25, edge - band * 0.5, r) * (1.0 - smoothstep(edge - band * 0.5, edge, r));
		float arcs = pow(fract(turn * 3.0 - game_time * 0.8), 5.0) + pow(fract(turn * 5.0 + game_time * 0.55), 8.0);
		col = over(col, vec4(core_color.rgb * shimmer, clamp(centre + line * arcs, 0.0, 1.0) * line));
	}
	if (eclipse > 0.0) {
		float disc = 1.0 - smoothstep(eclipse_size - soft, eclipse_size, r);
		float spikes = ring_noise(turn + game_time * 0.2, 24.0);
		float corona = smoothstep(eclipse_size * 0.8, eclipse_size, r)
				* (1.0 - smoothstep(eclipse_size, eclipse_size * (1.3 + 0.7 * spikes), r));
		float halo = (1.0 - smoothstep(eclipse_size, eclipse_size * 2.6, r)) * step(eclipse_size, r) * 0.45;
		col = over(col, vec4(ring_color.rgb, halo * eclipse));
		col = over(col, vec4(core_color.rgb, corona * eclipse));
		col = over(col, vec4(dark_color.rgb, disc * eclipse));
	}
	ALBEDO = col.rgb;
	ALPHA = col.w * fade;
}
