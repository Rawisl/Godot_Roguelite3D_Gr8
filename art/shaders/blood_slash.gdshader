shader_type spatial;
// The arc a scythe of blood leaves (BloodSlash, on AbyssShapes.crescent): a sheet of blood flung round, brightest at the edge,
// streaked along the stroke, in rags at its back. It is drawn from one end to the other, then tears into strings.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform float core_width : hint_range(0.0, 1.0) = 0.12;
uniform float ink_from : hint_range(0.0, 1.0) = 0.55;
// Set by the script: how much of the arc is drawn, and how far it has broken up.
uniform float drawn = 1.0;
uniform float broken = 0.0;
uniform float side = 1.0;

void fragment() {
	float along = side > 0.0 ? UV.x : 1.0 - UV.x;
	float behind = drawn - along;
	// Long strings along the stroke, finer ones over them.
	vec4 long_run = texture(flow_map, vec2(UV.y * 0.75 + along * 0.12, along * 0.32 - broken * 0.05));
	vec4 fine = texture(flow_map, vec2(UV.y * 1.9 - along * 0.1, along * 0.62 + 0.4));
	float run = long_run.b * 0.65 + fine.b * 0.35;
	float back = UV.y + (0.5 - run) * 0.95;
	float left = 1.05 - broken * 1.7 * (1.25 - run) - smoothstep(0.55, 1.05, back);
	float body = smoothstep(0.0, 0.25, left) * smoothstep(0.0, 0.035, behind) * smoothstep(0.0, 0.05, UV.y + 0.03);
	vec3 n = normalize(NORMAL * 0.8 + vec3((long_run.rg - 0.5) * 2.6 + (fine.rg - 0.5) * 1.6, 0.4));
	vec3 color = wet(mix(glow_color.rgb, ink_color.rgb * 1.6, smoothstep(ink_from - 0.25, ink_from + 0.3, back)), ink_color.rgb, core_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	float head = 1.0 - smoothstep(0.0, 0.2, behind);
	float core = (1.0 - smoothstep(core_width * 0.3, core_width, UV.y + (0.5 - fine.b) * 0.12 - head * 0.05)) * (1.0 - broken);
	ALBEDO = mix(color, core_color.rgb, core * (0.55 + 0.45 * fine.b));
	ALPHA = body * mix(0.96, 0.72, smoothstep(0.3, 0.9, back));
}
