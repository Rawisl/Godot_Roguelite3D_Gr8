shader_type spatial;
// The throat of the Brood Queen's portal (BroodPortal): a funnel with fire drawn round and down into it, a far light at
// its bottom, and a rim that comes apart into wisps. UV.x is 0 in the middle to 1 on the rim, UV.y round it.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/brood_fire.gdshaderinc"

uniform float twist = 0.55;
uniform float speed = 0.16;
// Set by the script: seconds, and how hot it is as something comes through.
uniform float clock = 0.0;
uniform float heat = 0.0;

void fragment() {
	float down = 1.0 - UV.x;
	float round_at = UV.y + down * twist + clock * speed * 0.6;
	float clouds = texture(noise_texture, vec2(round_at * 2.0, UV.x * 0.45 + clock * speed)).r;
	float wisps = texture(noise_texture, vec2(UV.x * 0.8 + clock * speed * 1.6 + clouds * 0.12, round_at * 1.0)).b;
	float arm = smoothstep(0.45, 0.95, wisps * 0.65 + clouds * 0.45);
	float rim = 1.0 - smoothstep(0.8 + clouds * 0.2, 0.92 + clouds * 0.2, UV.x);
	float far_light = exp(-UV.x * UV.x * 26.0) * (0.35 + heat);
	float hot = arm * smoothstep(0.1, 0.8, UV.x) * 0.85 + far_light + heat * down * 0.6 + exp(-pow((UV.x - 0.82) / 0.1, 2.0)) * 0.35;
	vec4 fire = burn(hot, clamp(hot * 1.6, 0.0, 1.0));
	vec3 deep = ink_color.rgb * 0.22 * UV.x;
	ALBEDO = (deep * (1.0 - fire.a) + fire.rgb) * rim;
	ALPHA = max(0.96 * (1.0 - fire.a) + fire.a, 0.0) * rim;
}
