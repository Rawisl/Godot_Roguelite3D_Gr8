shader_type spatial;
// Blood in small bodies: drops in the air, the drops that circle the priest. They wobble, are uneven, take the light of the
// field and keep a little of their own. The colour of the vertex tints them.
render_mode blend_mix, cull_back, shadows_disabled, specular_schlick_ggx;

uniform vec4 blood_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
// 0 the colour of the material, 1 that of the particle.
uniform float tint : hint_range(0.0, 1.0) = 1.0;
// Light of its own, and how far its shape gives.
uniform float inner : hint_range(0.0, 2.0) = 0.25;
uniform float wobble : hint_range(0.0, 0.5) = 0.16;
// Set by the script where there is one.
uniform float clock = 0.0;

varying vec4 own;
varying vec2 skin;

void vertex() {
	own = COLOR;
	vec3 place = MODEL_MATRIX[3].xyz;
	skin = vec2(UV.x * 0.6, VERTEX.y * 0.5) + vec2(clock * 0.21, -clock * 0.34);
	float give = sin(VERTEX.y * 7.0 + clock * 8.0 + place.x * 2.0) * 0.5 + sin(UV.x * 12.566 + clock * 5.3 + VERTEX.y * 4.0) * 0.5;
	VERTEX.xz *= 1.0 + give * wobble;
	VERTEX.x += sin(VERTEX.y * 4.0 - clock * 6.0) * wobble * 0.25 * clamp(0.3 - VERTEX.y, 0.0, 1.0);
}

void fragment() {
	vec3 blood = mix(blood_color.rgb, own.rgb, tint);
	vec4 flow = texture(flow_map, skin);
	NORMAL = normalize(NORMAL + vec3((flow.rg - 0.5) * 1.5 * rough_flow, 0.0));
	float turned = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(ink_color.rgb, blood * 0.75, flow.b * 0.8 + 0.2);
	ROUGHNESS = 0.14;
	SPECULAR = 0.75;
	EMISSION = blood * inner * (0.35 + flow.b * 0.5) * (1.0 - turned * 0.6) + core_color.rgb * flow.a * inner * 0.25;
	ALPHA = own.a;
	ALPHA_SCISSOR_THRESHOLD = 0.1;
}
