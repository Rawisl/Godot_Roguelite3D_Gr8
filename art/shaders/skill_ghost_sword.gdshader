shader_type spatial;
// A longsword drawn on one quad in the ghost look: blade with a point, cross guard, grip and
// pommel, a see-through body in the sword's colours with a bright outline and a light fuller down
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
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: a dimmer outline.
uniform float flicker = 1.0;

void fragment() {
	float x = UV.x - 0.5;
	float v = 1.0 - UV.y;
	float d = sword_shape(UV);
	float inside = 1.0 - smoothstep(-0.005, 0.005, d);
	float edge = inside * (1.0 - smoothstep(-edge_width, -edge_width * 0.4, d));
	float fuller = inside * step(v, blade_end * 0.92) * step(point_len * 0.8, v)
		* (1.0 - smoothstep(fuller_width * 0.5, fuller_width, abs(x)));
	vec4 acc = vec4(fill_color.rgb * fill_alpha, fill_alpha) * inside;
	acc = mix(acc, vec4(edge_color.rgb, 1.0), edge * mix(0.7, 1.0, flicker));
	acc = mix(acc, vec4(core_color.rgb * 0.8, 0.8), fuller);
	acc *= fade;
	ALBEDO = acc.rgb * mix(1.0, brightness, flicker);
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
