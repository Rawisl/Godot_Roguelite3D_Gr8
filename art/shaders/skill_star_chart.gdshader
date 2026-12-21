shader_type spatial;
// The ground of Star Chart: one flat mesh built by the effect from the outline of the area that hits. The mesh is a
// thin band along the outline and a fan inside it. UV.x is how far in the point is (0 on the outline, 1 at the middle),
// UV.y is 1 on the outline and falls to 0 across the band, so the bright edge ends exactly on the outline and nowhere
// past it. The vertex colour red is how close the outline point is to a star or to the commander (1 on a corner).
// `charge` brings in the fill and a faint pattern of stars, `converge` runs the light in from the outline (the corners
// first) to the middle, `flash` is the burst after it. The fill never goes far above `fill_alpha`, so what is drawn
// under it, the warnings of enemy attacks included, still reads. game_time comes from the effect, so it holds on
// Pause; `flicker` 0 (Reduce flashing) keeps the stars still and lowers the core.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 star_color : source_color = vec4(0.42, 0.62, 1.0, 1.0);
uniform vec4 indigo_color : source_color = vec4(0.16, 0.13, 0.46, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform float fill_alpha : hint_range(0.0, 0.6) = 0.3;
// Metres across one cell of the star pattern.
uniform float cell_m : hint_range(0.3, 4.0) = 1.1;
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float converge : hint_range(0.0, 1.5) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
// 1 lets the stars twinkle, 0 keeps them still (Reduce flashing).
uniform float flicker = 1.0;

varying vec2 v_ground;

void vertex() {
	v_ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Small round stars scattered one to a cell, some of them missing, twinkling slowly.
float star_field(vec2 ground) {
	vec2 cell = floor(ground / cell_m);
	vec2 local = fract(ground / cell_m);
	float found = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 h = hash22(cell + offset);
			float d = length(offset + h - local);
			float twinkle = 0.7 + 0.3 * sin(game_time * (1.0 + h.x * 2.0) + h.y * 6.2831);
			found += (1.0 - smoothstep(0.03, 0.09, d)) * step(0.45, h.x) * mix(1.0, twinkle, flicker);
		}
	}
	return min(found, 1.0);
}

void fragment() {
	float inward = UV.x;
	float edge = UV.y;
	float lag = (1.0 - COLOR.r) * 0.3;
	float lit = 1.0 - smoothstep(converge - 0.25, converge, inward + lag);
	float dots = star_field(v_ground) * charge * (0.45 + 0.55 * lit);
	vec3 core = core_color.rgb * mix(0.75, 1.0, flicker);
	vec3 col = mix(indigo_color.rgb, star_color.rgb, 0.3 + 0.7 * lit);
	col = mix(col, core, clamp(lit * 0.3 + flash * 0.5 * (1.0 - edge), 0.0, 1.0));
	col = mix(col, core, clamp(dots, 0.0, 1.0));
	float fill = fill_alpha * (0.35 + 0.65 * lit) * charge * (1.0 - edge);
	fill += flash * 0.22 * (1.0 - edge);
	float rim = pow(edge, 1.3) * clamp(0.3 * charge + 0.55 * lit + flash, 0.0, 1.0);
	col = mix(col, mix(star_color.rgb, core, 0.45 + 0.55 * flash), rim);
	float alpha = max(fill + dots * 0.45, rim * 0.95);
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0) * fade;
}
