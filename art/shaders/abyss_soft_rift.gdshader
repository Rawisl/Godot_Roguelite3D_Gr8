shader_type spatial;
// Broken ground (AbyssRupture in a soft look): the crack is only a thin uneven line of heat; round it the stone is scorched
// and lit from below. UV.x is the second it opens at, UV.y runs across it, twice as wide as the crack is.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
uniform float crack_width : hint_range(0.02, 1.0) = 0.13;
uniform float soot : hint_range(0.0, 1.0) = 0.6;
uniform float light : hint_range(0.0, 2.0) = 0.5;
uniform float open_time = 0.06;
// Set by the script: seconds since the blow, seconds it glows, and the whole life.
uniform float age = 0.0;
uniform float smoulder = 1.0;
uniform float life = 1.5;

varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float since = age - UV.x;
	if (since < 0.0) {
		discard;
	}
	float opened = clamp(since / open_time, 0.0, 1.0);
	float left = clamp((life - age) / 0.5, 0.0, 1.0);
	float heat = 1.0 - clamp(age / smoulder, 0.0, 1.0);
	float rough = billow(ground * 0.23);
	float fine = wisp(ground * 0.61);
	float off = abs(UV.y - 0.5 + (rough - 0.5) * 0.2) * 2.0 + (fine - 0.5) * 0.1;
	float wide = crack_width * opened * mix(0.35, 1.0, heat) * (0.55 + rough * 0.9);
	float line = 1.0 - smoothstep(wide * 0.45, wide, off);
	float white = (1.0 - smoothstep(0.0, wide * 0.55, off)) * smoothstep(0.5, 1.0, heat);
	float burnt = (1.0 - smoothstep(0.1, 0.85, off + (rough - 0.5) * 0.7)) * soot * opened;
	float lit = pow(max(1.0 - off, 0.0), 3.0) * light * heat * (0.5 + fine * 0.8) * opened;
	// Hot in places and out in others as it cools.
	float alive = smoothstep(0.0, 0.35, heat * 1.3 - fine * 0.5 + 0.1);
	vec3 hot = mix(glow_color.rgb * mix(0.35, 1.35, heat), core_color.rgb, white);
	float a = max(burnt, line);
	ALBEDO = (mix(ink_color.rgb * 0.35 * burnt, hot * line, line * mix(0.3, 1.0, alive)) + glow_color.rgb * lit) * left;
	ALPHA = a * left;
}
