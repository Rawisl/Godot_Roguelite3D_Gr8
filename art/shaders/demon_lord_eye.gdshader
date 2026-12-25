shader_type spatial;
// One shell of the abyss eye (LordEye): its wet dark ball with veins that glow, its iris of burning threads round the slit,
// or the slit itself. Each is a sphere pressed flat, its front to +Z.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 deep_color : source_color = vec4(0.05, 0.01, 0.07, 1.0);
uniform vec4 glow_color : source_color = vec4(0.66, 0.06, 0.3, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.76, 0.86, 1.0);
// 0 the ball, 1 the iris, 2 the slit.
uniform int shell = 0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.5);
	float around = atan(at.y, at.x) / 6.2831853;
	float r = length(at.xy) * 2.0;
	if (shell == 1) {
		// Threads that run in to the slit and burn at their inner ends, dark round the outside.
		float thread = wisp(vec2(around * 4.0, r * 0.16 - TIME * 0.05)) * 0.65 + billow(vec2(around * 9.0, r * 0.3 - TIME * 0.09)) * 0.35;
		float heat = clamp((1.0 - r) * 0.85 + (thread - 0.45) * 0.9, 0.0, 1.0);
		ALBEDO = burning(heat, deep_color.rgb, glow_color.rgb, core_color.rgb) * (1.0 - smoothstep(0.8, 1.0, r) * 0.8);
	} else if (shell == 2) {
		// White only down its middle.
		float off = abs(at.x) / max(0.16 * sqrt(max(1.0 - pow(at.y / 0.52, 2.0), 0.0)), 0.001);
		float gleam = 1.0 - off + (billow(vec2(at.y * 0.5, TIME * 0.25)) - 0.5) * 0.5;
		ALBEDO = mix(glow_color.rgb * 1.2, core_color.rgb, smoothstep(0.15, 0.7, gleam));
	} else {
		float wet = billow(at.xy * 0.35 + at.z * 0.2);
		float vein = smoothstep(0.84, 0.98, wisp(vec2(around * 3.0 + wet * 0.12, r * 0.22 - TIME * 0.02))) * smoothstep(0.55, 1.4, r);
		vec3 color = deep_color.rgb * (0.4 + wet) * (0.45 + 0.55 * facing);
		color += glow_color.rgb * (vein * (0.45 + 0.35 * sin(TIME * 5.0 + r * 3.0)) + rim * 0.75);
		// A wet light on it from above.
		ALBEDO = color + vec3(0.32, 0.24, 0.36) * pow(max(dot(NORMAL, normalize(vec3(-0.25, 0.75, 0.6))), 0.0), 18.0);
	}
}
