shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// The clock that hangs before the camera: over the dark, under the fox. A dark edge keeps it
// readable against the light of the portal.

#include "res://art/shaders/intro_film_clock.gdshaderinc"

void fragment() {
	float shape = clock(UV);
	float edge = textureLod(face, UV, 4.0).a * 0.6;
	ALBEDO = ink * shape;
	ALPHA = max(shape, edge) * opacity;
}
