shader_type spatial;
// A longsword drawn on one quad in the ghost look: blade with a point, cross guard, grip and
// pommel, a see-through body in the skill palette's colours with a bright outline and a light fuller down
// the blade. The quad's +Y runs from the point (bottom edge) to the pommel (top edge); its width
// is the guard. SkillAreaFx turns the quad about the sword's axis to face the camera and sets the
// colours and fade.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

// Colours come from the skill palette at run time; these defaults are only for the editor.
uniform vec4 fill_color : source_color = vec4(0.36, 0.4, 0.45, 1.0);
uniform vec4 edge_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 0.97, 1.0, 1.0);
#include "res://art/shaders/skill_sword_shape.gdshaderinc"

uniform float fill_alpha = 0.45;
// Width of the bright outline and of the fuller, as parts of the quad width.
uniform float edge_width = 0.05;
uniform float fuller_width = 0.03;
uniform float brightness = 1.4;
// Emissive gradient inside the blade: brighter towards both cutting edges and towards the point.
uniform float edge_glow = 0.45;
uniform float point_glow = 0.35;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: a dimmer outline.
uniform float flicker = 1.0;
// Energy gathered in the blade, 0 to 1: it fills from the guard to the point and brightens the outline.
uniform float charge = 0.0;
uniform float charge_gain = 1.6;
// 0 whole, 1 gone: the sword breaks into blocks that drop out from the point first, with a hot edge.
uniform float dissolve = 0.0;
uniform vec2 dissolve_cells = vec2(6.0, 16.0);
// Above this world height nothing is drawn (while a sword comes out of its portal).
uniform float clip_y = 100000.0;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

float cell_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	if (world_y > clip_y) {
		discard;
	}
	float x = UV.x - 0.5;
	float v = 1.0 - UV.y;
	float d = sword_shape(UV);
	float inside = 1.0 - smoothstep(-0.005, 0.005, d);
	float edge = inside * (1.0 - smoothstep(-edge_width, -edge_width * 0.4, d));
	float fuller = inside * step(v, blade_end * 0.92) * step(point_len * 0.8, v)
		* (1.0 - smoothstep(fuller_width * 0.5, fuller_width, abs(x)));
	float score = cell_hash(floor(UV * dissolve_cells)) * 0.7 + v * 0.3;
	if (score < dissolve) {
		discard;
	}
	float charged = step(0.001, charge);
	float on_blade = step(v, blade_end);
	float vb = v / max(blade_end, 0.001);
	float front = 1.0 - charge;
	float lit = smoothstep(front - 0.08, front, vb) * charged * on_blade;
	float band = exp(-pow((vb - front) / 0.06, 2.0)) * charged * on_blade;
	vec4 acc = vec4(fill_color.rgb * fill_alpha, fill_alpha) * inside;
	acc = mix(acc, vec4(edge_color.rgb * (1.0 + charge * charge_gain * 0.5), 1.0), edge * mix(0.7, 1.0, flicker));
	acc = mix(acc, vec4(core_color.rgb * 0.8, 0.8), fuller);
	float across = smoothstep(0.0, blade_half, abs(x)) * on_blade;
	float toward_point = (1.0 - clamp(vb, 0.0, 1.0)) * on_blade;
	acc.rgb += edge_color.rgb * (across * edge_glow + toward_point * point_glow) * inside * mix(0.5, 1.0, flicker);
	acc.rgb += core_color.rgb * (lit * 0.4 + band * 1.1) * charge_gain * inside * mix(0.6, 1.0, flicker);
	acc.a = max(acc.a, lit * 0.55 * inside);
	float rim = (1.0 - smoothstep(0.0, 0.1, score - dissolve)) * step(0.001, dissolve) * inside;
	acc.rgb += core_color.rgb * rim * 2.2;
	acc.a = max(acc.a, rim);
	acc *= fade;
	ALBEDO = acc.rgb * mix(1.0, brightness, flicker);
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
