shader_type spatial;
// The body of an orb of blood: thick liquid that keeps turning in on itself, bulging, with a heart that shines through where
// it is thin.
render_mode unshaded, blend_mix, cull_back, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform float swell = 0.2;
// Set by the script; below 0 it turns the other way.
uniform float turn = 0.0;

varying vec3 out_way;

vec2 laid(vec3 way) {
	return vec2(atan(way.x, way.z) / 6.28318 * 1.0, way.y * 0.42);
}

void vertex() {
	out_way = normalize(NORMAL);
	float bulge = textureLod(flow_map, laid(out_way) + vec2(turn * 0.8, turn * 0.35), 2.0).b - 0.5;
	bulge += 0.35 * sin(out_way.x * 4.0 + turn * 9.0) * sin(out_way.y * 5.0 - turn * 7.0);
	VERTEX += NORMAL * bulge * swell * 2.0 * length(VERTEX);
}

void fragment() {
	vec4 flow = flowing(laid(out_way), vec2(turn * 0.8, turn * 0.35));
	vec3 n = normalize(NORMAL + vec3(flow.xy * 1.3 * rough_flow, 0.0));
	vec3 color = wet(glow_color.rgb * 0.8, ink_color.rgb, core_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float open = smoothstep(0.55, 0.25, flow.z) * facing * facing;
	color = mix(color, glow_color.rgb * 1.3, open * 0.8);
	ALBEDO = mix(color, core_color.rgb, open * open * 0.7 + flow.w * facing * 0.25);
}
