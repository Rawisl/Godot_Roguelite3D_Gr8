shader_type spatial;
// The shell an altar keeps round the priest, a skin of running blood. It rises out of the ground as formed goes to 1, is
// hardly there while it is left alone, and where it is struck it gives, ripples and thickens.
render_mode unshaded, blend_mix, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform float body_alpha : hint_range(0.0, 1.0) = 0.05;
uniform float stream_alpha : hint_range(0.0, 1.0) = 0.3;
uniform float dent = 0.55;
// Set by the script.
uniform float formed = 1.0;
uniform float clock = 0.0;
uniform float hit = 0.0;
uniform vec3 hit_dir = vec3(0.0, 0.0, 1.0);

varying vec3 out_way;

void vertex() {
	out_way = normalize(NORMAL);
	float face = dot(out_way, hit_dir);
	float ring = sin((1.0 - face) * 24.0 - (1.0 - hit) * 16.0) * smoothstep(0.1, 0.9, face);
	VERTEX -= NORMAL * (smoothstep(0.55, 1.0, face) * dent - ring * 0.16) * hit;
	VERTEX += NORMAL * 0.05 * sin(out_way.y * 7.0 + clock * 1.7 + out_way.x * 5.0);
}

void fragment() {
	float turn = atan(out_way.x, out_way.z) / 6.28318;
	float high = out_way.y * 0.5 + 0.5;
	// It runs down it and round it, in sheets and strings.
	vec4 flow = texture(flow_map, vec2(turn * 2.0 + high * 0.35 - clock * 0.03, high * 0.75 + clock * 0.09));
	vec4 over = texture(flow_map, vec2(turn * 3.0 - high * 0.5 + 0.3, high * 1.3 + clock * 0.15));
	float stream = smoothstep(0.35, 0.9, flow.a + over.a * 0.5) + smoothstep(0.62, 0.9, flow.b) * 0.6;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4) * (0.45 + over.b * 0.9);
	float top = formed * 1.15;
	float there = 1.0 - smoothstep(top - 0.05, top, high + (flow.b - 0.5) * 0.22 * step(formed, 0.995));
	float lip = there * smoothstep(top - 0.2, top - 0.03, high + (flow.b - 0.5) * 0.22) * (1.0 - smoothstep(0.94, 1.0, formed));
	float face = dot(out_way, hit_dir);
	float wave = 1.0 - smoothstep(0.0, 0.14, abs((1.0 - face) - (1.0 - hit) * 1.1 + (flow.b - 0.5) * 0.1));
	float struck = hit * (wave + smoothstep(0.35, 0.95, face) * (0.3 + flow.a * 1.4));
	vec3 n = normalize(NORMAL + vec3((flow.rg - 0.5) * 2.0 + (over.rg - 0.5), 0.0));
	vec3 color = wet(glow_color.rgb * 0.9, ink_color.rgb, core_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	ALBEDO = color + core_color.rgb * struck * flow.a * 0.6;
	ALPHA = clamp(body_alpha + stream * stream_alpha + edge * 0.42 + lip * 0.75 + struck * 0.7, 0.0, 0.94) * there;
}
