shader_type spatial;
// The stroke of a claw, a tail or a pair of jaws of the Black Dragon (DragonSlash): a thin line of light along the edge
// and streaks of force dragged after it, torn by noise as they go out. UV.x runs along the stroke, UV.y in from its edge.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/dragon_fire.gdshaderinc"

// Set by the script: which way it runs, 0 to 1 over the stroke, 1 to 0 as it goes out.
uniform float side = 1.0;
uniform float share = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
// Metres it is long, for the noise.
uniform float length_m = 10.0;

void fragment() {
	float done = side > 0.0 ? UV.x : 1.0 - UV.x;
	float behind = share * 1.04 - done;
	// Long along the stroke, fine across it.
	float streak = texture(noise_map, vec2(done * length_m * 0.05 + seed, UV.y * 0.9 + seed)).r;
	float fine = texture(noise_map, vec2(done * length_m * 0.09 - seed, UV.y * 2.3)).a;
	float depth = UV.y + (streak - 0.5) * 0.35;
	float ends = smoothstep(0.0, 0.1, done) * (1.0 - smoothstep(0.93, 1.0, done));
	float dense = (1.0 - depth) * 1.6 - fine * mix(0.5, 1.2, 1.0 - fade) - clamp(behind, 0.0, 1.0) * 0.22 - (1.0 - fade) * 0.5;
	float shown = smoothstep(0.0, 0.5, dense) * step(0.0, behind) * ends;
	float hot = clamp(dense * 0.62 + (1.0 - smoothstep(0.0, 0.25, behind)) * 0.35, 0.0, 1.0);
	float edge = (1.0 - smoothstep(0.0, 0.07, UV.y + (fine - 0.5) * 0.05)) * step(0.0, behind) * ends * fade;
	float light = smoothstep(0.2, 0.8, hot);
	vec3 color = dragon_heat(hot, 0.0) * shown * mix(0.7, 1.25, light) + (bright_color.rgb * 0.6 + 0.4) * edge;
	ALBEDO = color;
	ALPHA = shown * mix(0.75, 0.55, light);
}
