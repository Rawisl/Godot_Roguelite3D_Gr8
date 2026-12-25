shader_type spatial;
// The hide of the Black Dragon as it burns away after its death: the same flesh (demon_flesh), eaten away in torn patches from
// the ends of the body toward its heart, with a burning edge. The light in its cracks grows first.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec4 rim_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
uniform float rim_strength = 2.0;
uniform float rim_width = 0.6;
uniform vec4 edge_color : source_color = vec4(0.78, 0.44, 1.0, 1.0);
uniform vec4 heat_color : source_color = vec4(1.0, 0.6, 0.22, 1.0);
uniform vec4 char_color : source_color = vec4(0.05, 0.02, 0.07, 1.0);
// Metres of the burning edge, and patches to a metre.
uniform float edge = 0.3;
uniform float flakes = 1.0;
// Set by the script, in the space of the body: its heart, and how far from it the body still stands.
uniform vec3 heart = vec3(0.0, 2.5, 0.0);
uniform float left = 100.0;

varying vec3 place;
varying vec3 out_way;

void vertex() {
	place = VERTEX;
	out_way = NORMAL;
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

// How soon a place goes: big pieces of it at different times, torn along their edges.
float patch_at(vec3 p, vec3 n) {
	vec3 by = pow(abs(n), vec3(3.0));
	by /= by.x + by.y + by.z;
	float big = texture(noise_map, p.zy * 0.12 * flakes).r * by.x + texture(noise_map, p.xz * 0.12 * flakes).r * by.y + texture(noise_map, p.xy * 0.12 * flakes).r * by.z;
	float fine = texture(noise_map, p.zy * 0.4 * flakes).a * by.x + texture(noise_map, p.xz * 0.4 * flakes).a * by.y + texture(noise_map, p.xy * 0.4 * flakes).a * by.z;
	return big * 0.7 + fine * 0.3;
}

void fragment() {
	float own = patch_at(place, normalize(out_way));
	float stands = left - length(place - heart) - own * 2.6;
	if (stands < 0.0) {
		discard;
	}
	float burnt = 1.0 - smoothstep(edge, edge * 5.0, stands);
	float fire = 1.0 - smoothstep(0.0, edge, stands);
	vec3 skin = albedo_color.rgb * COLOR.rgb * texture(albedo_texture, UV).rgb;
	ALBEDO = mix(skin, char_color.rgb, burnt);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	float facing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 glow = rim_color.rgb * smoothstep(1.0 - rim_width, 1.0, facing) * rim_strength * (1.0 - burnt * 0.6);
	float ember = smoothstep(0.45, 0.8, texture(noise_map, place.xz * 0.6 + place.y * 0.4).a) * burnt;
	EMISSION = glow + mix(edge_color.rgb, heat_color.rgb, pow(fire, 3.0) * 0.8) * (fire * fire * 2.4 + ember * 0.6);
}
