shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The clock that lies on the ground while the number falls.

#include "res://art/shaders/intro_film_clock.gdshaderinc"

void fragment() {
	ALBEDO = ink;
	ALPHA = clock(UV) * opacity;
}
