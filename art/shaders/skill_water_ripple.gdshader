shader_type spatial;
// A ripple of water running out over the ground from a point, with two weaker rings behind the front,
// drawn from a formula on a flat square whose half size is the edge it reaches. The front has the
// same uneven shape and sits on the same line as the foam at the front of skill_water_surge, so the
// rings ride on the spilled water. progress is the radius of the front as a share of that edge;
// strength dims the whole ring.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.88, 0.96, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.3, 0.62, 1.0, 1.0);
uniform float ring_width = 0.04;
uniform float ring_gap = 0.12;
// Same as the surge: how much the front bulges and dips, and where the foam sits behind the front.
uniform float wobble = 0.04;
uniform float reach = 0.93;
uniform float foam_offset = 0.03;
uniform float progress = 0.0;
uniform float strength = 1.0;
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float front_r = progress * reach * (1.0 + wobble * sin(ang * 7.0 + progress * 9.0) + wobble * 0.6 * sin(ang * 13.0 - progress * 7.0));
	float d = r - front_r + foam_offset;
	float front = exp(-pow(d / ring_width, 2.0));
	float second = exp(-pow((d + ring_gap) / ring_width, 2.0)) * 0.5;
	float third = exp(-pow((d + ring_gap * 2.0) / ring_width, 2.0)) * 0.25;
	float a = clamp(front + second + third, 0.0, 1.0) * strength * fade * (1.0 - smoothstep(0.9, 1.0, r));
	ALBEDO = mix(glow_color.rgb, core_color.rgb, front) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
