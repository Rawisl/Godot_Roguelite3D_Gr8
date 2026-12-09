shader_type spatial;
render_mode cull_disabled;

#include "res://art/shaders/toon_common.gdshaderinc"
#include "res://art/shaders/hazard_realm_light.gdshaderinc"

uniform float rock_rise = 1.0;

void vertex() {
	VERTEX.y -= 6.0 * (1.0 - rock_rise);
}

void fragment() {
	toon_surface(UV, ALBEDO, ROUGHNESS, AO, AO_LIGHT_AFFECT);
	ALBEDO *= vec3(0.63, 0.43, 0.84) * hazard_light_amount(hazard_light_edge(SCREEN_UV));
}
