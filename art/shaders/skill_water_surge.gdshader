shader_type spatial;
// Water spilling out over the ground when a column lands, drawn from a formula on a flat square whose
// half size is the edge it reaches. A thick sheet runs out with a swollen, foamy front; behind it the
// middle thins out as the water drains outward. progress is the radius of the front as a share of that
// edge.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.88, 0.96, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.3, 0.62, 1.0, 1.0);
// How far the thinning of the middle has come, as a share of the front's radius, and its softness.
uniform float drain = 0.55;
uniform float soft = 0.18;
uniform float wobble = 0.04;
// Share of the square's half size that is the skill's radius, so the uneven front stays inside it.
uniform float reach = 0.93;
uniform float progress = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	// The front is not a perfect circle: it bulges and dips.
	float front = progress * reach * (1.0 + wobble * sin(ang * 7.0 + progress * 9.0) + wobble * 0.6 * sin(ang * 13.0 - progress * 7.0));
	float inside = smoothstep(front, front - 0.04, r);
	// The sheet gets thicker toward the front, and the middle drains away as it runs out.
	float depth = clamp(r / max(front, 0.001), 0.0, 1.0);
	float hole = smoothstep(front * drain - soft, front * drain + soft, r);
	float sheet = (0.25 + 0.55 * pow(depth, 2.0)) * hole * inside;
	float foam = exp(-pow((r - front + 0.03) / 0.05, 2.0));
	float a = clamp(sheet + foam * 0.9, 0.0, 1.0) * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(foam + depth * 0.3, 0.0, 1.0)) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
