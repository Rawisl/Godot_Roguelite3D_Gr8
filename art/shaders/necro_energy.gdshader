shader_type spatial;
// The Necromancer's cel-banded magic on 3D shapes: beams, orbs, the bubble, pillars and columns.
// Flat colour steps with an ink edge, so it holds up over the bright arena where additive glow
// washes out.
render_mode unshaded, blend_mix, cull_back, shadows_disabled, depth_draw_never;

uniform vec4 color_core : source_color = vec4(0.97, 0.92, 1.0, 1.0);
uniform vec4 color_mid : source_color = vec4(0.62, 0.36, 0.98, 1.0);
uniform vec4 color_edge : source_color = vec4(0.22, 0.06, 0.42, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float alpha_max : hint_range(0.0, 1.0) = 0.9;
// Streaks running along V (the length of a cylinder).
uniform float scroll = 3.0;
uniform float tile_u = 6.0;
uniform float tile_v = 3.0;
// 1: a see-through shell, clear in the middle, with the edges of its facets drawn (the bubble).
uniform float shell : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Value noise that wraps around U every tile_u steps, so a cylinder has no seam.
float noise_u(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), u.x),
			mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), u.x), u.y);
}

void fragment() {
	vec3 n = NORMAL;
	if (shell > 0.5) {
		n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	}
	float facing = abs(dot(normalize(n), normalize(VIEW)));
	float period = max(1.0, floor(tile_u));
	float flow = noise_u(vec2(UV.x * period, UV.y * tile_v - TIME * scroll), period);
	vec3 color;
	float alpha;
	if (shell > 0.5) {
		float rim = 1.0 - facing;
		// Flat normals jump at a facet's edge, which is where the lines go.
		float line = step(0.06, length(fwidth(n)));
		color = mix(color_mid.rgb, color_edge.rgb, step(0.78, rim));
		color = mix(color, color_core.rgb, max(line, step(0.55, rim) * step(rim, 0.7)));
		alpha = max(mix(0.1, 0.75, step(0.5, rim)) + step(0.62, flow) * 0.12, line * 0.7);
	} else {
		float level = facing * 0.75 + (flow - 0.5) * 0.7;
		color = mix(color_edge.rgb, color_mid.rgb, step(0.32, level));
		color = mix(color, color_core.rgb, step(0.82, level));
		alpha = mix(0.75, 1.0, step(0.32, level));
	}
	ALBEDO = color;
	ALPHA = clamp(alpha * alpha_max * fade, 0.0, 1.0);
}
