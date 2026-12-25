shader_type spatial;
// The ribbon behind a drop or an orb of blood (BloodTail). UV.x is how old a place is, UV.y across it. Round and wet at the
// body, then strings, then nothing.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform float strength : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	float across = (UV.y - 0.5) * 2.0;
	vec4 flow = texture(flow_map, vec2(UV.y * 0.42, UV.x * 0.3 - TIME * 0.5));
	float width = (1.0 - UV.x) * (0.55 + 0.7 * flow.b);
	float body = 1.0 - smoothstep(width * 0.75, width, abs(across));
	// Torn along its length, more and more toward the end.
	body *= smoothstep(0.0, 0.25, flow.b + 0.42 - UV.x * 0.95);
	vec3 n = tube(across / max(width, 0.02), vec2(dFdx(UV.y), dFdy(UV.y)));
	n = normalize(n + vec3((flow.rg - 0.5) * 1.6, 0.0));
	ALBEDO = wet(glow_color.rgb * 0.8, ink_color.rgb, core_color.rgb, n, vec3(0.0, 0.0, 1.0), normalize(vec3(0.3, 0.75, 0.6)));
	ALPHA = body * strength * (1.0 - smoothstep(0.7, 1.0, UV.x));
}
