shader_type spatial;
// Power let go at a point in the air, in a soft look (parry_ripple.gd): the air is pushed out in a torn ring of light and
// smoke round a flash that goes at once. The same values as demon_duelist_ripple.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Set by the script: 0 to 1 over its run, and how bright the middle flashes.
uniform float share = 0.0;
uniform float flash = 1.0;
uniform float toward_camera = 0.6;

void vertex() {
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	middle.xyz -= normalize(middle.xyz) * toward_camera;
	POSITION = PROJECTION_MATRIX * vec4(middle.xyz + vec3(VERTEX.xy, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	float run = 1.0 - (1.0 - share) * (1.0 - share);
	float left = 1.0 - share;
	// Streaks that run outward, torn off the ring.
	float streak = wisp(vec2(a * 2.0, r * 0.2 - run * 0.5)) * 0.6 + billow(vec2(a * 5.0, r * 0.5 - run * 0.7)) * 0.4;
	float front = run * 0.82 + (streak - 0.5) * 0.07;
	float wide = mix(0.1, 0.32, run);
	float ring = smoothstep(front - wide, front, r) * (1.0 - smoothstep(front, front + 0.07, r));
	float heat = ring * ring * (0.2 + 0.7 * streak) * left;
	float spot = pow(max(1.0 - r / (0.3 + 0.3 * run), 0.0), 2.0) * (1.0 - smoothstep(0.0, 0.55, share)) * flash * (0.7 + 0.5 * streak);
	float seen = clamp(heat * 1.3 + spot, 0.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, r));
	ALBEDO = burning(clamp(heat * 0.9 + spot * 1.1, 0.0, 1.0), ink_color.rgb, glow_color.rgb, core_color.rgb) * seen;
	ALPHA = seen * 0.4;
}
