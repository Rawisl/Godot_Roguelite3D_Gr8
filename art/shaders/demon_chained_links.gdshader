shader_type spatial;
// Links of the Chained Dragon's chains, drawn as a MultiMesh: rusted iron with a sheen on the faces turned up, so that a
// chain is read over red ground. Heat runs along it from its first link to its last; the bars of a hot link glow, its
// outside stays iron the longest.

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 iron_color : source_color = vec4(0.5, 0.26, 0.14, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.9, 0.68, 0.5, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.3, 0.06, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform float sheen : hint_range(0.0, 2.0) = 0.55;
uniform float glow = 1.7;
// Set per mesh: 0 to 1, and how many links there are.
uniform float heat = 0.0;
uniform float links = 1.0;

varying float place;
varying float own;
varying vec3 facet;
varying vec3 at;
varying vec3 flat_to;

void vertex() {
	place = (float(INSTANCE_ID) + 0.5) / max(links, 1.0);
	own = fract(sin(float(INSTANCE_ID) * 12.99) * 437.58);
	facet = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	at = VERTEX;
	flat_to = abs(NORMAL);
}

void fragment() {
	float up = clamp(dot(normalize(facet), normalize(vec3(0.3, 0.85, 0.42))), 0.0, 1.0);
	// The front of the heat.
	float hot = heat * smoothstep(0.0, 0.35, heat * 1.4 - place) * mix(0.75, 1.0, own);
	// Rust in patches, bare metal where it is rubbed, dirt in the pits.
	vec3 share = flat_to / (flat_to.x + flat_to.y + flat_to.z);
	vec4 grain = texture(noise_texture, at.zy * 0.95 + own * 3.0) * share.x + texture(noise_texture, at.xz * 0.95 + own * 3.0) * share.y + texture(noise_texture, at.xy * 0.95 + own * 3.0) * share.z;
	float bare = smoothstep(0.55, 0.9, grain.r * 0.5 + grain.a * 0.5 + up * 0.15);
	float pit = mix(0.45, 1.1, smoothstep(0.05, 0.6, grain.g));
	vec3 iron = mix(iron_color.rgb * mix(0.7, 1.05, own), vec3(0.42, 0.37, 0.34), bare * 0.75) * pit;
	ALBEDO = mix(iron, iron * 0.4, hot);
	ROUGHNESS = mix(roughness, 0.32, bare);
	SPECULAR = mix(0.2, 0.75, bare);
	METALLIC = bare * 0.35;
	vec3 fire = mix(hot_color.rgb, core_color.rgb, smoothstep(0.75, 1.0, hot) * up * 0.7);
	EMISSION = sheen_color.rgb * pow(up, 6.0) * sheen * (0.25 + 0.75 * bare) * (1.0 - hot * 0.5) + fire * hot * glow * mix(0.55, 1.0, up) * mix(0.3, 1.2, smoothstep(0.12, 0.62, grain.r * 0.55 + grain.a * 0.45));
}
