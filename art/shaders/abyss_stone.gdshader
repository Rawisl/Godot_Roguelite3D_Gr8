shader_type spatial;
// Ground, stones and crystals a blow pushes up (AbyssRupture): dark facets with a cold sheen, lit red-hot from below.
// UV.y is the height on the piece.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 stone_color : source_color = vec4(0.13, 0.11, 0.15, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.42, 0.36, 0.48, 1.0);
// How much of its own light a piece has: 0 for plain stone, 1 for crystal.
uniform float crystal : hint_range(0.0, 1.0) = 0.0;
// How hot the ground makes its foot.
uniform float foot_heat : hint_range(0.0, 2.0) = 0.35;
// Set by the script, 1 to 0 as it cools.
uniform float heat = 1.0;

varying vec3 facet;

void vertex() {
	facet = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float lit = clamp(0.5 + 0.5 * dot(normalize(facet), normalize(vec3(0.35, 0.85, 0.4))), 0.0, 1.0);
	vec3 color = mix(stone_color.rgb * 0.45, sheen_color.rgb, lit * lit);
	float low = 1.0 - smoothstep(0.0, 0.55, UV.y);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// Dark inside, the light of its own only on the faces turned up and along its rim.
	color = mix(color, glow_color.rgb * lit, crystal * lit * lit * mix(0.35, 0.8, heat));
	color += (glow_color.rgb * low * 1.2 + core_color.rgb * low * low * 0.35) * heat * foot_heat;
	color += mix(glow_color.rgb, core_color.rgb, 0.3) * edge * crystal * 0.7;
	ALBEDO = color;
}
