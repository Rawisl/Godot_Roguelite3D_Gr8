shader_type spatial;
// Blood that runs over a body in streams, clots carried down it, or up again when flow runs backward.
render_mode unshaded, blend_mix, cull_back, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
#include "res://art/shaders/soft_body.gdshaderinc"
uniform float clots_per_metre = 0.9;
// Set by the script.
uniform float flow = 0.0;
uniform float bright = 0.0;

varying float high;
varying float round_it;

float clot_at(float height) {
	return pow(0.5 + 0.5 * sin(6.28318 * (height * clots_per_metre + flow)), 3.0);
}

void vertex() {
	high = VERTEX.y;
	round_it = VERTEX.x * 0.6 + VERTEX.z * 0.2;
	VERTEX += NORMAL * (clot_at(high) * 0.045 + textureLod(flow_map, vec2(round_it, high * 0.3 + flow * 0.3), 1.0).b * 0.03);
	VERTEX = bent(VERTEX);
}

void fragment() {
	vec4 skin = texture(flow_map, vec2(round_it, high * 0.3 + flow * 0.3));
	vec3 n = normalize(NORMAL + vec3((skin.rg - 0.5) * 1.6 * rough_flow, 0.0));
	vec3 color = wet(glow_color.rgb * 0.75, ink_color.rgb, core_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	ALBEDO = color + glow_color.rgb * clot_at(high) * (0.15 + bright * 0.5) + core_color.rgb * skin.a * bright * 0.2;
}
