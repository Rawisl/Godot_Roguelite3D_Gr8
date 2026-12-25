shader_type spatial;
// Fire welling up out of broken ground (AbyssRupture in a soft look): sheets of flame along the cracks, torn into tongues and
// out of step. UV.x is the second a place opens at, UV.y 0 at the ground to 1 at the top.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
uniform float body : hint_range(0.0, 1.0) = 0.45;
uniform float stature = 1.7;
uniform float rise_time = 0.1;
uniform float sink_time = 0.6;
// Set by the script.
uniform float age = 0.0;
uniform float calm = 1.0;

varying float level;
varying vec2 ground;

void vertex() {
	float since = age - UV.x;
	level = clamp(since / rise_time, 0.0, 1.0) * (1.0 - clamp((since - rise_time) / sink_time, 0.0, 1.0));
	ground = VERTEX.xz;
	VERTEX.y *= max(level, 0.001) * stature;
}

void fragment() {
	float along = ground.x * 0.21 + ground.y * 0.17;
	float roll = billow(vec2(along, UV.y * 0.3 - age * 0.9));
	float torn = wisp(vec2(along * 2.3 + roll * 0.1, UV.y * 0.35 - age * 1.4)) * 0.6 + roll * 0.4;
	float heat = (1.0 - UV.y) * 0.85 + (torn - 0.72) * 1.35;
	float seen = smoothstep(0.05, 0.45, heat) * smoothstep(0.0, 0.35, level) * smoothstep(0.0, 0.2, UV.y);
	ALBEDO = burning(clamp(heat * mix(0.6, 1.0, level), 0.0, 1.0), ink_color.rgb, glow_color.rgb, core_color.rgb) * seen * calm;
	ALPHA = seen * body;
}
