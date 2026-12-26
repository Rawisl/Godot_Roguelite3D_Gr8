shader_type spatial;
// The cape and the wings of the Demon Lord: the flesh of the dark point demons (demon_flesh.gdshader) that bends. It hangs
// from its root along `along`; the script tells it how far its middle and its end are left behind, and waves run down it.
// Its inner side is drawn too, or the ground shines through the hairlines between its strips.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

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

group_uniforms cloth;
// The way it runs from its root, and metres of it.
uniform vec3 along = vec3(0.0, -1.0, 0.0);
uniform float length_of_it = 4.3;
// Metres the waves throw it, and how many there are to a metre down and across it.
uniform float wave = 0.16;
uniform vec2 waves = vec2(1.5, 1.9);
uniform float wave_speed = 3.2;
// The way the waves throw it.
uniform vec3 face = vec3(0.0, 0.0, 1.0);
// Set by the script: metres its middle and its end hang off, seconds, and how hard the air pulls at it.
uniform vec3 sway_middle = vec3(0.0);
uniform vec3 sway_end = vec3(0.0);
uniform float clock = 0.0;
uniform float gust = 0.35;

void vertex() {
	// A wing to the right runs the other way: only how far out counts.
	float down = clamp(abs(dot(VERTEX, along)) / length_of_it, 0.0, 1.0);
	vec3 across_way = cross(along, face);
	float across = dot(VERTEX, across_way);
	float turn = down * length_of_it * waves.x + across * waves.y - clock * wave_speed;
	float loose = down * down;
	VERTEX += sway_middle * 2.0 * down * (1.0 - down) + sway_end * loose;
	VERTEX += face * (sin(turn) + 0.45 * sin(turn * 1.9 + across * 2.3 + 1.7)) * wave * loose * gust;
	NORMAL = normalize(NORMAL - across_way * cos(turn) * waves.y * wave * 2.2 * down * gust);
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
