shader_type spatial;
// A sign of the Demon Lord's rite (lord_seal.gd): two thin rings with marks on them, turning against each other round an
// empty middle.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.66, 0.06, 0.3, 1.0);
uniform vec4 ink_color : source_color = vec4(0.06, 0.01, 0.09, 1.0);
uniform float line_width : hint_range(0.005, 0.1) = 0.025;
uniform float outer_marks = 16.0;
uniform float inner_marks = 9.0;
// Set by the script.
uniform float spread = 1.0;
uniform float fade = 1.0;
uniform float turn = 0.0;
uniform float lit = 0.0;

float band(float r, float a, float edge, float deep, float marks) {
	float line = 1.0 - smoothstep(line_width * 0.6, line_width, abs(r - edge));
	float cell = abs(fract(a / 6.2831853 * marks) - 0.5) * 2.0;
	float within = step(edge - deep, r) * step(r, edge);
	// Wedges that point inward.
	float wedge = within * (1.0 - smoothstep(0.75, 1.0, cell / max(0.55 * (r - edge + deep) / deep, 0.001)));
	return max(line, wedge);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) / max(spread, 0.05);
	float r = length(p);
	float a = atan(p.y, p.x);
	float mark = max(band(r, a + turn, 0.94, 0.14, outer_marks), band(r, a - turn * 1.4, 0.7, 0.1, inner_marks));
	float shade = smoothstep(0.5, 0.75, r) * (1.0 - smoothstep(0.94, 1.0, r)) * 0.35;
	vec3 color = mix(ink_color.rgb, mix(glow_color.rgb, core_color.rgb, 0.25 + 0.75 * lit), mark);
	ALBEDO = color;
	ALPHA = max(mark, shade) * fade;
}
