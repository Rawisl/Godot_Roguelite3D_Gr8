shader_type spatial;
// The path a sword has just cut through the air as streaks of fire (AbyssTrail in a soft look). UV.x is how old a place is,
// 0 at the blade to 1 where it ends; UV.y runs from the point of the sword to its hilt.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.9;
uniform float body : hint_range(0.0, 1.0) = 0.5;
// Set by the script, 1 to 0 as it goes out.
uniform float fade = 1.0;

void fragment() {
	float strand = billow(vec2(UV.x * 0.3, UV.y * 0.5)) * 0.65 + wisp(vec2(UV.x * 0.4, UV.y * 0.9)) * 0.35;
	float heat = (1.0 - UV.x) * 0.95 - UV.y * 0.55 + (strand - 0.6) * 0.8;
	heat += exp(-UV.y * 14.0) * (1.0 - UV.x) * 0.5;
	float seen = smoothstep(0.0, 0.5, heat) * fade * strength * (1.0 - smoothstep(0.75, 1.0, UV.y));
	ALBEDO = burning(clamp(heat, 0.0, 1.0), ink_color.rgb, glow_color.rgb, core_color.rgb) * seen;
	ALPHA = seen * body;
}
