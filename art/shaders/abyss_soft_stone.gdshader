shader_type spatial;
// Stones and crystal a blow pushes up, in a soft look (AbyssRupture): rough rock with light in its fissures, or black glass
// with fire caught inside and light only along its rim. UV.y is the height on the piece.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 stone_color : source_color = vec4(0.1, 0.085, 0.12, 1.0);
uniform vec4 sheen_color : source_color = vec4(0.3, 0.26, 0.35, 1.0);
// 0 for plain stone, 1 for crystal.
uniform float crystal : hint_range(0.0, 1.0) = 0.0;
uniform float foot_heat : hint_range(0.0, 2.0) = 0.35;
uniform float veins : hint_range(0.0, 1.0) = 0.5;
// Set by the script, 1 to 0 as it cools.
uniform float heat = 1.0;

varying vec3 facet;
varying vec3 at;

void vertex() {
	facet = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	at = VERTEX + vec3(chance_of(float(INSTANCE_ID)) * 9.0);
}

void fragment() {
	vec2 skin = vec2(at.x + at.z * 0.7, at.y * 0.8 + at.z * 0.3);
	float rough = billow(skin * 0.55) * 0.6 + puff(skin * 1.3) * 0.4;
	float lit = clamp(0.45 + 0.5 * dot(normalize(facet), normalize(vec3(0.35, 0.85, 0.4))) + (rough - 0.5) * 0.5, 0.0, 1.0);
	vec3 color = mix(stone_color.rgb * 0.4, sheen_color.rgb, lit * lit * (0.5 + rough * 0.6));
	float low = 1.0 - smoothstep(0.0, 0.6, UV.y + (rough - 0.5) * 0.35);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Fire deep in the glass, that shifts as it is looked at from another side.
	float deep = billow(skin * 0.4 + VIEW.xy * 0.25);
	color += glow_color.rgb * crystal * smoothstep(0.62, 0.98, deep) * (0.25 + 0.6 * heat);
	float vein = smoothstep(0.86, 0.97, wisp(skin * 0.42)) * veins;
	color += mix(glow_color.rgb, core_color.rgb, 0.25) * vein * heat * (0.35 + low);
	color += (glow_color.rgb * low * 0.95 + core_color.rgb * low * low * low * 0.3) * heat * foot_heat;
	color += glow_color.rgb * edge * crystal * 0.75;
	ALBEDO = color;
}
