shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// The mark under a demon set alight: two rings, the outer one toothed and turning.
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU;
	float outer = 1.0 - smoothstep(0.03, 0.05, abs(r - 0.86));
	float inner = 1.0 - smoothstep(0.015, 0.03, abs(r - 0.6));
	float tooth = fract(a * 8.0 + TIME * 0.3);
	float teeth = step(r, 0.86) * step(0.86 - 0.2 * (1.0 - abs(tooth - 0.5) * 4.0), r) * step(0.25, tooth) * step(tooth, 0.75);
	float warm = (1.0 - smoothstep(0.2, 0.9, r)) * 0.3;
	ALBEDO = mix(vec3(1.0, 0.32, 0.03), vec3(1.0, 0.82, 0.25), max(outer, teeth));
	ALPHA = fade * max(max(outer, teeth), max(inner * 0.8, warm * (0.7 + 0.3 * sin(TIME * 7.0))));
}
