shader_type spatial;
// A low wave of force running over the ground (AbyssShock): a ring with a steep front, bright along its crest.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Set by the script, 0 to 1 over its run.
uniform float share = 0.0;

void vertex() {
	// Its back closes up on its front as it thins.
	VERTEX.xz = mix(VERTEX.xz, normalize(VERTEX.xz) * 0.97, share * 0.45);
	VERTEX.y *= 1.0 + 0.08 * sin(atan(VERTEX.x, VERTEX.z) * 7.0 + share * 10.0);
}

void fragment() {
	float left = 1.0 - share * share;
	// Torn into streaks that run outward, more as it thins.
	float chance = fract(sin(floor(UV.x * 260.0) * 127.1) * 43758.5453);
	float torn = smoothstep(share * 0.9 - 0.15, share * 0.9 + 0.1, chance);
	vec3 color = mix(ink_color.rgb, glow_color.rgb * 1.4, smoothstep(0.1, 0.7, UV.y));
	ALBEDO = mix(color, core_color.rgb, smoothstep(0.75, 1.0, UV.y) * left);
	ALPHA = smoothstep(0.0, 0.9, UV.y) * left * torn * 0.85;
}
