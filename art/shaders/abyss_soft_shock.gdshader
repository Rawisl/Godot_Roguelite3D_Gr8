shader_type spatial;
// A wave of force over the ground as the dust and fire it drives before it (AbyssShock in a soft look): a low rolling bank
// with a torn crest, hot along its foot, that thins as it runs out. On AbyssShapes.shock().
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
uniform vec4 dust_color : source_color = vec4(0.2, 0.15, 0.24, 1.0);
// Times the noise goes round it: whole numbers, or it has a seam.
uniform float rolls = 5.0;
uniform float body : hint_range(0.0, 1.0) = 0.6;
// Set by the script, 0 to 1 over its run.
uniform float share = 0.0;

void vertex() {
	VERTEX.xz = mix(VERTEX.xz, normalize(VERTEX.xz) * 0.95, share * 0.3);
	VERTEX.y *= 0.8 + 0.35 * sin(UV.x * 6.2831853 * 3.0 + share * 5.0) * sin(UV.x * 6.2831853 * 7.0 - share * 3.0);
}

void fragment() {
	float around = UV.x * rolls;
	float roll = puff(vec2(around, UV.y * 0.35 + share * 0.9)) * 0.6 + billow(vec2(around * 2.0, UV.y * 0.7 + share * 1.7)) * 0.4;
	float left = 1.0 - share * share;
	float high = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.35, 1.0, UV.y + (0.5 - roll) * 0.8));
	float thick = high + (roll - 0.55) * 0.9 * high - share * 0.35;
	float seen = smoothstep(0.05, 0.6, thick) * left;
	float heat = clamp((1.0 - UV.y) * 1.1 * left * roll + (1.0 - share) * 0.25 * roll, 0.0, 1.0);
	vec3 color = mix(dust_color.rgb * (0.5 + roll), burning(heat, ink_color.rgb, glow_color.rgb, core_color.rgb), smoothstep(0.2, 0.6, heat));
	ALBEDO = color * seen;
	ALPHA = seen * body;
}
