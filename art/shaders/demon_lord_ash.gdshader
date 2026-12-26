shader_type spatial;
// The body of the Demon Lord as it dies (LordDeath): the flesh of the dark point demons (demon_flesh.gdshader) that first
// splits open with light and then burns away to ash from the ends of it in to its heart.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/boss_hide.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
// Tints or darkens the whole race.
uniform vec4 albedo_color : source_color = vec4(1.0);

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(0.66, 0.06, 0.3, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.76, 0.86, 1.0);
// How much of the noise there is on a metre, metres from its heart the fire starts at, and metres its edge glows for.
uniform float detail = 0.24;
uniform float far = 7.0;
uniform float edge_width = 0.35;
// Set by the script: where its heart is, how far it has split, 0 to 1, and how far it is burnt, 0 to 1.
uniform vec3 heart = vec3(0.0);
uniform float split = 0.0;
uniform float burnt = 0.0;

group_uniforms rim;
uniform vec4 rim_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
// 0 for none.
uniform float rim_strength : hint_range(0.0, 4.0) = 2.0;
// How far it reaches in from the edge: 0 hardly at all, 1 over the whole body.
uniform float rim_width : hint_range(0.0, 1.0) = 0.6;
// Share of it that is left on faces turned to the ground.
uniform float rim_below : hint_range(0.0, 1.0) = 0.25;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	vec2 skin = place.xz * detail + place.y * vec2(0.13, -0.19);
	float rough = billow(skin) * 0.6 + puff(skin * 2.3) * 0.4;
	// Metres the fire still has to go before it gets here.
	float left = (1.0 - burnt) * (far + 1.6) - length(place - heart) - (rough - 0.5) * 2.4 - 0.4;
	if (burnt > 0.0 && left < 0.0) {
		discard;
	}
	// The light along the edge keeps to the shape of the body: on every crease it would only glitter.
	vec3 smooth_normal = NORMAL;
	HideDetail hide = hide_at(UV, COLOR.rgb);
	NORMAL = hide_normal(NORMAL, dFdx(VERTEX), dFdy(VERTEX), vec2(dFdx(hide.height), dFdy(hide.height)));
	ALBEDO = albedo_color.rgb * hide.paint * texture(albedo_texture, UV).rgb;
	METALLIC = 0.0;
	SPECULAR = hide.shine;
	ROUGHNESS = hide.rough;
	float edge = 1.0 - clamp(dot(smooth_normal, VIEW), 0.0, 1.0);
	float up = (INV_VIEW_MATRIX * vec4(smooth_normal, 0.0)).y;
	float rim = smoothstep(1.0 - rim_width, 1.0, edge) * mix(rim_below, 1.0, smoothstep(-0.4, 0.5, up));
	float vein = smoothstep(1.0 - split * 0.2, 1.02 - split * 0.02, wisp(skin * 0.7 + rough * 0.06)) * step(0.001, split);
	float char_share = burnt > 0.0 ? 1.0 - smoothstep(0.0, 1.8, left) : 0.0;
	float brink = burnt > 0.0 ? 1.0 - smoothstep(0.0, edge_width, left) : 0.0;
	ALBEDO *= 1.0 - 0.85 * char_share;
	EMISSION = rim_color.rgb * rim * rim_strength * mix(0.55, 1.15, hide.stain) * (1.0 - char_share);
	EMISSION += glow_color.rgb * vein * 0.95 + core_color.rgb * pow(vein, 4.0) * 0.25 * split;
	EMISSION += glow_color.rgb * brink * 1.8 + core_color.rgb * pow(brink, 3.0) * 0.45;
}
