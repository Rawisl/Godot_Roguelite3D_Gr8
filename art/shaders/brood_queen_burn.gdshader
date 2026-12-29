shader_type spatial;
// The Brood Queen as her own fire takes her: the flesh of the demons (demon_flesh), burnt away from the ends of her body
// in toward the nest. The skin blackens ahead of the fire, glows where it eats, and is gone behind it.
render_mode cull_disabled, diffuse_burley, specular_disabled;

#include "res://art/shaders/brood_fire.gdshaderinc"

#include "res://art/shaders/boss_hide.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
// Set by the script: 0 whole to 1 gone, where the fire ends, and how far off it begins, in metres of her own space.
uniform float burnt = 0.0;
uniform vec3 heart = vec3(0.0, 2.7, -0.8);
uniform float far = 8.5;

varying vec3 at;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	at = VERTEX;
}

void fragment() {
	float noise = texture(noise_texture, at.xz * 0.21 + at.y * 0.13).r * 0.65 + texture(noise_texture, at.zy * 0.5 + at.x * 0.2).r * 0.35;
	// How much longer this place holds out.
	float left = 1.25 - length(at - heart) / far * 0.85 + (noise - 0.5) * 0.5 - burnt * 1.75;
	if (left < 0.0) {
		discard;
	}
	float begun = smoothstep(0.0, 0.12, burnt);
	float eaten = exp(-left * 16.0) * begun;
	float charred = (1.0 - smoothstep(0.0, 0.5, left)) * begun;
	float cracks = exp(-pow(texture(noise_texture, at.xz * 0.3 + at.y * 0.21).g / 0.09, 2.0)) * charred;
	ALBEDO = albedo_color.rgb * hide_at(UV, COLOR.rgb).paint * texture(albedo_texture, UV).rgb * mix(1.0, 0.12, charred);
	ROUGHNESS = 1.0;
	EMISSION = glow_color.rgb * (eaten * 2.2 + cracks * 1.3) + core_color.rgb * pow(eaten, 3.0) * 1.6;
}
