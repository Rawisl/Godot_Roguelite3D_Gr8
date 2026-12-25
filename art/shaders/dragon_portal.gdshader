shader_type spatial;
// A gate the Black Dragon opens in the air (DragonPortal): fire that streams off a ring, and behind it a dark that winds
// down far deeper than the ring is, lit orange from below when something comes through. On a flat quad, from both sides.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/dragon_fire.gdshaderinc"

// Set by the script: 0 shut to 1 open, how hot its middle is, seconds.
uniform float open = 1.0;
uniform float heat = 0.0;
uniform float clock = 0.0;

varying vec3 eye;

void vertex() {
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) / max(open, 0.02);
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2832;
	vec2 slant = normalize(eye).xy / max(abs(normalize(eye).z), 0.35) * vec2(1.0, -1.0);
	// Four floors of the whirl, each deeper, smaller and slower.
	vec3 deep = ink_color.rgb * 0.35;
	for (float i = 0.0; i < 4.0; i += 1.0) {
		vec2 q = p - slant * (0.06 + 0.09 * i);
		float qr = length(q);
		float qa = atan(q.y, q.x) / 6.2832;
		float arm = texture(noise_map, vec2(qa * 2.0 + qr * (0.9 + 0.3 * i) - clock * (0.32 - 0.05 * i) + i * 0.23, qr * 0.5 - clock * 0.12)).r;
		float shown = smoothstep(0.52, 0.86, arm) * (1.0 - smoothstep(0.3, 0.62 - 0.06 * i, qr));
		deep += mix(glow_color.rgb, bright_color.rgb, arm * 0.5) * shown * (0.75 - 0.15 * i);
	}
	float below = 1.0 - smoothstep(0.0, 0.5, length(p - slant * 0.3));
	deep += core_color.rgb * below * heat * 1.5 + glow_color.rgb * below * 0.25;
	float hole = 1.0 - smoothstep(0.52, 0.6, r);
	// The ring: fire that leaves it slantwise.
	float slow = texture(noise_map, vec2(a * 3.0 - r * 0.7 + clock * 0.13, r * 0.55 - clock * 0.42)).r;
	float fast = texture(noise_map, vec2(a * 6.0 - r * 1.1 + clock * 0.2, r * 0.9 - clock * 0.8)).a;
	float ring = 1.0 - smoothstep(0.0, 0.4, max(r - 0.56, 0.0)) - smoothstep(0.0, 0.12, max(0.56 - r, 0.0));
	float dense = ring * 1.35 - fast * 0.55 - (1.0 - slow) * 0.45 + heat * 0.15;
	float shown = smoothstep(0.0, 0.4, dense) * (1.0 - smoothstep(0.88, 1.0, r));
	float hot = clamp(dense * 0.85 + heat * 0.2 + (slow - 0.5) * 0.3, 0.0, 1.0);
	float light = smoothstep(0.15, 0.7, hot);
	vec3 fire = dragon_heat(hot, heat) * shown * mix(0.75, 1.05, light);
	ALBEDO = (deep * hole * (1.0 - shown * 0.5) + fire) * step(0.02, open);
	ALPHA = max(hole * 0.95, shown * mix(0.8, 0.6, light)) * step(0.02, open);
}
