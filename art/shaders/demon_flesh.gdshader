shader_type spatial;
// Skin, bone and gore of the dark point demons: the colours painted on the vertices times one texture, with a thin
// violet light along the edges of the body, so a dark demon stands off ground as dark as itself.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/boss_hide.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
// Tints or darkens the whole race.
uniform vec4 albedo_color : source_color = vec4(1.0);

group_uniforms rim;
uniform vec4 rim_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
// 0 for none.
uniform float rim_strength : hint_range(0.0, 4.0) = 2.0;
// How far it reaches in from the edge: 0 hardly at all, 1 over the whole body.
uniform float rim_width : hint_range(0.0, 1.0) = 0.6;
// Share of it that is left on faces turned to the ground.
uniform float rim_below : hint_range(0.0, 1.0) = 0.25;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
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
	EMISSION = rim_color.rgb * rim * rim_strength * mix(0.55, 1.15, hide.stain);
}
