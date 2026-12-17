shader_type spatial;
// Crystal core on the front of the chest bone of the Skeletal Centipede. Dull and nearly dark while the armor holds,
// neon once the armor breaks, red when the boss is enraged.
// glow, glow_energy and enraged are driven by the script (CentipedeCore); every colour is a
// uniform of boss_centipede_core.tres (see art/palette.md).
// Unshaded: the crystal glows and its own rim stands in for the light. A lit shader of its own
// compiled for over two and a half seconds in the wave-10 boss intro on the web build.
render_mode cull_back, unshaded;

uniform vec4 dull_color : source_color = vec4(0.227, 0.141, 0.282, 1.0);
uniform vec4 neon_color : source_color = vec4(0.627, 0.251, 1.0, 1.0);
// Highlight on the rim and facets while lit.
uniform vec4 hot_color : source_color = vec4(0.922, 0.839, 1.0, 1.0);
uniform vec4 enraged_color : source_color = vec4(1.0, 0.176, 0.176, 1.0);
uniform vec4 enraged_hot_color : source_color = vec4(1.0, 0.788, 0.722, 1.0);
// Share of the neon colour tinting the dull crystal while it is not lit (albedo only, no glow).
uniform float dull_inner : hint_range(0.0, 1.0) = 0.12;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float rim_strength : hint_range(0.0, 4.0) = 1.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.25;

// Light the unlit crystal keeps, standing in for the sun on a lit surface.
const float DULL_SHADE = 0.75;

// Set by the script.
uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform float glow_energy = 2.5;
uniform float enraged : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 lit_color = mix(neon_color.rgb, enraged_color.rgb, enraged);
	vec3 hot = mix(hot_color.rgb, enraged_hot_color.rgb, enraged);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	vec3 dull = mix(dull_color.rgb, neon_color.rgb, dull_inner);
	// Unlit, the dull crystal takes about the shade the toon bodies around it get from the sun.
	vec3 body = mix(dull, lit_color, glow) * DULL_SHADE;
	// Nothing glows while unlit.
	ALBEDO = body + lit_color * glow * glow_energy + hot * fresnel * rim_strength * glow;
}
