shader_type spatial;
// Blood that winds itself up out of the ground (on BloodShapes.hoop): sheets of it that climb round and round, torn open
// between them and at the top.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform float wound = 0.8;
uniform float strength : hint_range(0.0, 1.0) = 0.9;
// Set by the script.
uniform float clock = 0.0;
uniform float left = 1.0;

void vertex() {
	float lump = textureLod(flow_map, vec2(UV.x * 2.0 - clock * 0.3, UV.y * 0.4 - clock * 0.4), 1.0).b;
	VERTEX.xz *= 0.82 + 0.4 * lump;
	VERTEX.y += (lump - 0.4) * 0.35 * UV.y;
}

void fragment() {
	vec2 at = vec2(UV.x * 2.0 + UV.y * wound - clock * 0.42, UV.y * 0.4 - clock * 0.35);
	vec4 flow = texture(flow_map, at);
	vec4 fine = texture(flow_map, at * vec2(2.0, 2.3) + 0.3);
	float run = flow.b * 0.7 + fine.b * 0.3;
	float body = smoothstep(0.0, 0.2, run - 0.34 - UV.y * 0.42 - (1.0 - left) * 0.9);
	vec3 n = normalize(NORMAL + vec3((flow.rg - 0.5) * 2.2 + (fine.rg - 0.5) * 1.2, 0.0));
	vec3 color = wet(glow_color.rgb * 0.85, ink_color.rgb, core_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	ALBEDO = color + glow_color.rgb * flow.a * 0.5;
	ALPHA = body * strength * smoothstep(0.0, 0.06, UV.y + 0.02);
}
