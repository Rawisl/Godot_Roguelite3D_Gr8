shader_type spatial;
// Clotted blood and scraps of flesh: nearly black, rough, wet in places.
render_mode cull_back, shadows_disabled, specular_schlick_ggx;

#include "res://art/shaders/blood_wet.gdshaderinc"
uniform float lit : hint_range(0.0, 3.0) = 1.25;

varying vec4 own;
varying vec3 at;

void vertex() {
	own = COLOR;
	at = VERTEX;
}

void fragment() {
	vec4 flow = texture(flow_map, at.xy * 0.7 + at.z);
	NORMAL = normalize(NORMAL + vec3((flow.rg - 0.5) * 1.4 * rough_flow, 0.0));
	ALBEDO = own.rgb * lit * (0.35 + flow.b * 0.8);
	ROUGHNESS = mix(0.2, 0.75, flow.b);
	SPECULAR = 0.6;
	EMISSION = own.rgb * 0.12;
}
