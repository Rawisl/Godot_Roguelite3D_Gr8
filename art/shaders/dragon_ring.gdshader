shader_type spatial;
// Force that runs out over the ground from the Black Dragon (DragonRing): the front of a roar or of a landing, a wall of
// torn dark with light at its foot. UV.x round it, UV.y 0 at its foot to 1 at its top.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/dragon_fire.gdshaderinc"

// Set by the script.
uniform float share = 0.0;
uniform float clock = 0.0;

void fragment() {
	float slow = texture(noise_map, vec2(UV.x * 5.0, UV.y * 0.35 - clock * 0.7)).r;
	float fast = texture(noise_map, vec2(UV.x * 11.0 + 0.3, UV.y * 0.8 - clock * 1.5)).a;
	float dense = 1.3 - UV.y * 1.2 - fast * mix(0.5, 1.2, share) + (slow - 0.5) * 0.7;
	float shown = smoothstep(0.0, 0.5, dense) * (1.0 - smoothstep(0.6, 1.0, share));
	float hot = clamp(dense * 0.8 - UV.y * 0.35 - share * 0.25, 0.0, 1.0);
	float light = smoothstep(0.2, 0.75, hot);
	ALBEDO = dragon_heat(hot, 0.0) * shown * mix(0.7, 1.25, light);
	ALPHA = shown * mix(0.85, 0.6, light);
}
