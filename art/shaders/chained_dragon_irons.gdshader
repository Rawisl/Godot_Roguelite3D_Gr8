shader_type spatial;
// The irons riveted on the Chained Dragon: collar, cuffs, the ball on its tail, the chain round its wings. The painted
// light and dark of the model tints rust; hot, the metal glows through from its hollows.

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 iron_color : source_color = vec4(0.5, 0.26, 0.14, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.9, 0.68, 0.5, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.3, 0.06, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform float sheen : hint_range(0.0, 2.0) = 0.5;
uniform float glow = 1.6;
// Set per mesh, 0 to 1.
uniform float heat = 0.0;

varying vec3 facet;
varying vec3 at;
varying vec3 flat_to;

void vertex() {
	facet = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	at = VERTEX;
	flat_to = abs(NORMAL);
}

void fragment() {
	float up = clamp(dot(normalize(facet), normalize(vec3(0.3, 0.85, 0.42))), 0.0, 1.0);
	float worn = clamp(dot(COLOR.rgb, vec3(0.4)) * 1.5, 0.35, 1.5);
	// Rust in patches, bare metal where it is rubbed, dirt in the pits.
	vec3 share = flat_to / (flat_to.x + flat_to.y + flat_to.z);
	vec4 grain = texture(noise_texture, at.zy * 0.45) * share.x + texture(noise_texture, at.xz * 0.45) * share.y + texture(noise_texture, at.xy * 0.45) * share.z;
	float bare = smoothstep(0.55, 0.9, grain.r * 0.5 + grain.a * 0.5 + up * 0.15);
	float pit = mix(0.45, 1.1, smoothstep(0.05, 0.6, grain.g));
	ALBEDO = mix(iron_color.rgb * worn, vec3(0.42, 0.37, 0.34) * worn, bare * 0.7) * pit * mix(1.0, 0.45, heat);
	ROUGHNESS = mix(roughness, 0.32, bare);
	SPECULAR = mix(0.2, 0.75, bare);
	METALLIC = bare * 0.35;
	vec3 fire = mix(hot_color.rgb, core_color.rgb, smoothstep(0.7, 1.0, heat) * up * 0.6);
	EMISSION = sheen_color.rgb * pow(up, 6.0) * sheen * (0.25 + 0.75 * bare) * (1.0 - heat * 0.5) + fire * heat * heat * glow * mix(0.6, 1.0, up) * mix(0.3, 1.2, smoothstep(0.12, 0.62, grain.r * 0.55 + grain.a * 0.45));
}
