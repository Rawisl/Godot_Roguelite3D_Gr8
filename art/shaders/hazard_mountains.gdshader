shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_back;

#include "res://art/shaders/hazard_realm_light.gdshaderinc"

uniform vec3 crevices : source_color = vec3(0.040, 0.021, 0.081);
uniform vec3 exposed_faces : source_color = vec3(0.235, 0.117, 0.350);
uniform vec3 haze : source_color = vec3(0.292, 0.145, 0.412);
uniform vec3 edge_light : source_color = vec3(0.51, 0.25, 0.65);
// The sea of cloud under the mountains, taken as it is.
uniform vec3 cloud_sea = vec3(0.49, 0.29, 0.67);
varying vec3 local_position;
varying vec3 local_normal;
uniform float rock_rise = 1.0;
uniform float rock_motion_time = 0.0;

void vertex() {
	float bob = sin(rock_motion_time * (0.72 + COLOR.g * 0.34) + COLOR.g * TAU) * 0.28;
	VERTEX.y += bob * rock_rise - 9.0 * COLOR.b * (1.0 - rock_rise);
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 normal = normalize(local_normal);
	vec3 toward_island = normalize(vec3(-local_position.x, 9.0, -local_position.z));
	float inner_facet = max(dot(normal, toward_island), 0.0);
	float cap_light = max(normal.y, 0.0) * 0.27;
	float facet = clamp(inner_facet * 0.77 + cap_light + (COLOR.r - 0.5) * 0.21, 0.0, 1.0);
	vec3 stone = mix(crevices, exposed_faces, facet);
	float fresnel = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	stone += edge_light * fresnel * fresnel * inner_facet * (1.0 - UV.y) * 0.12;

	// Plum-colored aerial perspective thickens into the lower strata without alpha overdraw.
	float banks = sin(local_position.x * 0.29 + local_position.z * 0.23 + COLOR.g * 6.0) * 0.09;
	float buried = smoothstep(0.29, 0.98, UV.y + banks);
	float distant = smoothstep(18.0, 35.0, length(local_position.xz)) * 0.27;
	vec3 fog = haze * (0.79 + COLOR.g * 0.23 + banks);
	float cloud_bank = (1.0 - smoothstep(-29.0, -13.0, local_position.y + banks * 20.0)) * 0.83;
	vec3 color = mix(stone, mix(fog, cloud_sea, cloud_bank),
			max(cloud_bank, mix(distant, 0.95, buried)));
	ALBEDO = color * hazard_light_amount(hazard_light_edge(SCREEN_UV));
}
