shader_type spatial;
// Laid over a part of a unit that fights for the commander whose own material is not a toon one (see
// enemy_ally.gdshaderinc).
render_mode unshaded, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/enemy_ally.gdshaderinc"

void fragment() {
	vec4 look = ally_look(NORMAL, VIEW);
	ALBEDO = look.rgb;
	ALPHA = look.a;
}
