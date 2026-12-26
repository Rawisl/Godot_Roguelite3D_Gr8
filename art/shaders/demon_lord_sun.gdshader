shader_type spatial;
// The black sun over the Demon Lord's rite: a disc of nothing with a corona whose colour tells which ground burns next.
// Drawn on a square that always faces the lens.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 disc_color : source_color = vec4(0.015, 0.005, 0.025, 1.0);
uniform vec4 calm_color : source_color = vec4(0.42, 0.24, 0.6, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.16, 0.14, 1.0);
uniform vec4 outer_color : source_color = vec4(0.62, 0.24, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.93, 0.95, 1.0);
// Radius of the disc against the square.
uniform float disc : hint_range(0.1, 0.8) = 0.3;
// 0 the ground near him, 1 the ground far off; how strongly it burns; how far it has risen.
uniform float kind = 0.0;
uniform float power = 0.0;
uniform float risen = 1.0;
uniform float clock = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	float size = disc * smoothstep(0.0, 1.0, risen);
	vec3 burns = mix(calm_color.rgb, mix(inner_color.rgb, outer_color.rgb, kind), smoothstep(0.0, 0.25, power));
	// Threads of light that stream out, or are drawn in when the ground near him is to burn.
	float way = mix(1.0, -1.0, kind) * mix(0.0, 1.0, step(0.02, power));
	float thread = wisp(vec2(a * 5.0, r * 0.35 + clock * 0.16 * way - clock * 0.03)) * 0.6 + billow(vec2(a * 11.0, r * 0.5 - clock * 0.08)) * 0.4;
	float reach = mix(0.17, 0.36, power) * (0.55 + thread);
	float glow = exp(-max(r - size, 0.0) / max(reach, 0.01) * 1.6) * smoothstep(size - 0.02, size + 0.01, r);
	float rim = 1.0 - smoothstep(0.0, mix(0.02, 0.05, power), abs(r - size - 0.01));
	float edge = 1.0 - smoothstep(0.82, 1.0, r);
	vec3 light = burns * (0.7 + 0.9 * power) * glow + mix(burns, core_color.rgb, 0.6 + 0.4 * power) * rim;
	float inside = 1.0 - smoothstep(size - 0.015, size, r);
	ALBEDO = mix(light / max(max(glow, rim), 0.001), disc_color.rgb, inside);
	ALPHA = clamp(max(max(glow * (0.8 + 0.4 * power), rim), inside) * edge * smoothstep(0.0, 0.3, risen), 0.0, 1.0);
}
