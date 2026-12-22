shader_type spatial;
// The floor of the dark point map.

#include "res://art/shaders/dark_point_ground.gdshaderinc"

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = ground_color(place);
	ROUGHNESS = 1.0;
}
