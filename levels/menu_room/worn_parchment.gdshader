shader_type canvas_item;
render_mode unshaded;

#include "res://art/shaders/cell_noise.gdshaderinc"

uniform vec2 sheet_size;
uniform vec4 paper : source_color;
uniform sampler2D fibers : source_color, repeat_enable, filter_linear;

// A tapering split, measured from one end of the sheet. Negative values are missing paper.
float rip(vec2 p, float width, float depth, float slant) {
	float cut = abs(p.x + p.y * slant) - width * (1.0 - p.y / depth);
	return max(cut, p.y - depth);
}

float fold(float distance_to_fold) {
	return 0.10 * exp(-abs(distance_to_fold + 2.0) * 0.24)
		- 0.12 * exp(-abs(distance_to_fold - 3.0) * 0.12);
}

void fragment() {
	vec2 p = UV * sheet_size;
	float coarse = value_noise(p * 0.009);
	float blot = value_noise(p * 0.035);
	float ragged = value_noise(p * 0.14);
	float grain = value_noise(p * 0.56);
	float tooth = 16.0 * (blot - 0.5) + 9.0 * (ragged - 0.5) + 5.0 * (grain - 0.5);
	vec2 edge = min(p, sheet_size - p);
	vec2 bottom = vec2(p.x, sheet_size.y - p.y);
	float torn = edge.y - (10.0 + 16.0 * coarse + tooth);
	// A few deeper tears between landmarks, plus the small bites all along the edges.
	vec2 skew = vec2(tooth * 0.85 + (coarse - 0.5) * 29.0, ragged * 6.0);
	torn = min(torn, rip(p + skew - vec2(183.0, 0.0), 46.0, 97.0, 0.65));
	torn = min(torn, rip(p + skew - vec2(482.0, 0.0), 18.0, 78.0, -0.42));
	torn = min(torn, rip(p + skew - vec2(1864.0, 0.0), 56.0, 93.0, -0.55));
	torn = min(torn, rip(bottom + skew - vec2(650.0, 0.0), 63.0, 85.0, 0.82));
	torn = min(torn, rip(bottom + skew - vec2(1363.0, 0.0), 30.0, 101.0, -0.46));
	torn = min(torn, rip(bottom + skew - vec2(1910.0, 0.0), 23.0, 74.0, 0.37));
	float holes = 70.0 * (0.76 - blot * 0.65 - ragged * 0.35) + edge.y * 0.42 - 19.0;
	torn = min(torn, holes);
	if (torn < 0.0) {
		discard;
	}

	// Keep stains strongest near the outside, away from names and controls.
	float rim = min(edge.x * 0.83 - 28.0, min(torn * 2.5, edge.y - 18.0));
	float wear = 1.0 - smoothstep(0.0, 118.0, rim + tooth * 1.5);
	float damp = smoothstep(0.65, 0.92, coarse * 0.73 + blot * 0.27);
	float flecks = smoothstep(0.72, 0.94, ragged * 0.7 + grain * 0.3);
	vec3 base = texture(fibers, p / 710.0).rgb;
	vec3 color = mix(paper.rgb, base, 0.25 + 0.36 * wear + 0.14 * blot);
	float stain = wear * (0.18 + 0.5 * coarse) + damp * 0.24 + flecks * (0.10 + wear);
	color *= 1.0 - vec3(0.46, 0.64, 0.85) * clamp(stain, 0.0, 1.0);
	color *= 1.0 + (grain - 0.5) * 0.085;
	color *= 1.0 + fold(p.x - 610.0 + UV.y * 34.0 + tooth * 0.16)
		+ fold(p.x - 1460.0 - UV.y * 22.0 + tooth * 0.13)
		+ fold(p.y - 578.0 - UV.x * 20.0 + tooth * 0.18);
	color = mix(vec3(0.26, 0.105, 0.038), color, smoothstep(0.0, 8.0 + 7.0 * ragged, torn));
	color += vec3(0.26, 0.19, 0.11) * (1.0 - smoothstep(0.0, 2.8, torn));
	COLOR = vec4(color, 1.0);
}
