// The whole toon family in one body and two programs. toon and toon_cloth_tint are this file and nothing else;
// toon_dither and toon_stealth define TOON_FADES before it, for what can fade away. The Hazard realm's floating
// rocks use toon itself.
// WebGL compiles every lit shader for over a second on the first page load (three versions each:
// sun, omni light, faded), and they used to be four programs. Each part does
// nothing at its defaults, so a material only sets what its old shader had.
// Not one program for all: a shader that can discard keeps the graphics card from skipping what lies hidden behind
// something nearer, even when it never does. With it in every rock, tree and unit an Intel UHD drew the cave
// twice as slowly.

#include "res://art/shaders/toon_common.gdshaderinc"
#include "res://art/shaders/hazard_realm_light.gdshaderinc"
// Cracks and soot on the fortress wall as it loses HP (toon_dither's wall materials, shows_wear).
#include "res://art/shaders/fortress_wear.gdshaderinc"
// The look of a unit that fights for the commander (is_ally, set by HeroAlly).
#include "res://art/shaders/enemy_ally.gdshaderinc"

#ifdef TOON_FADES
// Dither (toon_dither): opacity of an occluder or the commander model, set through DitherFade or
// ChaseCameraFade. A plain uniform: an instance uniform reads wrong on the Web build.
uniform float dither_alpha : hint_range(0.0, 1.0) = 1.0;
// Stealth (toon_stealth): opacity of a partly visible unit, set by stealth_model.gd.
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
// How far the edges of a hidden unit break up into drifting noise, set by stealth_model.gd; 0 none.
uniform float smear : hint_range(0.0, 1.0) = 0.0;
#endif
// Light the surface gives off on its own (the assassin's eyes); black for none.
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glow_energy = 0.0;
// Where the surface glows, multiplied in (the laser pillar's orb and eyes); white for all of it.
uniform sampler2D glow_texture : source_color, hint_default_white, filter_linear_mipmap;
// Cloth tint (toon_cloth_tint): multiplies everything but the bones (light, nearly grey texels of
// the skeleton texture, in the texture's own sRGB values) by cloth_color; white for none.
uniform vec4 cloth_color : source_color = vec4(1.0);
uniform float bone_min_brightness : hint_range(0.0, 1.0) = 0.66;
uniform float bone_max_saturation : hint_range(0.0, 1.0) = 0.32;
// Hazard realm (the floating rocks, hazard_room.gd): how far the rock has risen into place, 1 when there, and
// the colour the realm's light gives it (hazard_room.gd sets it); white for none.
uniform float rock_rise = 1.0;
uniform vec4 realm_tint = vec4(1.0);
uniform bool is_ally = false;

#ifdef TOON_FADES
// Ordered dither (discard) so a fading mesh still sorts like a solid one.
const float BAYER_8X8[64] = float[](
	0.0, 32.0, 8.0, 40.0, 2.0, 34.0, 10.0, 42.0,
	48.0, 16.0, 56.0, 24.0, 50.0, 18.0, 58.0, 26.0,
	12.0, 44.0, 4.0, 36.0, 14.0, 46.0, 6.0, 38.0,
	60.0, 28.0, 52.0, 20.0, 62.0, 30.0, 54.0, 22.0,
	3.0, 35.0, 11.0, 43.0, 1.0, 33.0, 9.0, 41.0,
	51.0, 19.0, 59.0, 27.0, 49.0, 17.0, 57.0, 25.0,
	15.0, 47.0, 7.0, 39.0, 13.0, 45.0, 5.0, 37.0,
	63.0, 31.0, 55.0, 23.0, 61.0, 29.0, 53.0, 21.0);
#endif

void vertex() {
	VERTEX.y -= 6.0 * (1.0 - rock_rise);
	wear_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wear_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
#ifdef TOON_FADES
	float alpha = min(dither_alpha, opacity);
	if (smear > 0.0) {
		// Soft waves of noise eat the silhouette, so a hidden unit reads as a blur.
		float edge = 1.0 - abs(dot(NORMAL, VIEW));
		float wave = 0.5 + 0.5 * sin(FRAGCOORD.y * 0.35 + TIME * 6.0 + 2.5 * sin(FRAGCOORD.x * 0.06 - TIME * 3.0));
		alpha *= 1.0 - smear * smoothstep(0.2, 0.85, edge) * wave;
	}
	if (alpha < 1.0) {
		ivec2 p = ivec2(FRAGCOORD.xy) % 8;
		if (alpha <= (BAYER_8X8[p.y * 8 + p.x] + 0.5) / 64.0) {
			discard;
		}
	}
#endif
	toon_surface(UV, ALBEDO, ROUGHNESS, AO, AO_LIGHT_AFFECT);
	if (cloth_color.rgb != vec3(1.0)) {
		vec3 t = pow(texture(albedo_texture, UV).rgb, vec3(1.0 / 2.2));
		float brightness = dot(t, vec3(0.2126, 0.7152, 0.0722));
		float top = max(t.r, max(t.g, t.b));
		float saturation = top > 0.0 ? (top - min(t.r, min(t.g, t.b))) / top : 0.0;
		float bone = smoothstep(bone_min_brightness - 0.06, bone_min_brightness + 0.04, brightness)
			* (1.0 - smoothstep(bone_max_saturation - 0.05, bone_max_saturation + 0.05, saturation));
		ALBEDO *= mix(cloth_color.rgb, vec3(1.0), bone);
	}
	if (shows_wear && fortress_wear > 0.0) {
		ALBEDO = wear_surface(ALBEDO, wear_position, wear_normal);
	}
	if (realm_tint.rgb != vec3(1.0)) {
		ALBEDO *= realm_tint.rgb * hazard_light_amount(hazard_light_edge(SCREEN_UV));
	}
	if (glow_energy > 0.0) {
		EMISSION = glow.rgb * glow_energy * texture(glow_texture, UV).rgb;
	}
	if (is_ally) {
		vec4 look = ally_look(NORMAL, VIEW);
		ALBEDO *= 1.0 - look.a;
		EMISSION = EMISSION * (1.0 - look.a) + look.rgb;
	}
}
