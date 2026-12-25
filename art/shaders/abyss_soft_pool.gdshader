shader_type spatial;
// Ground the Demon Lord has left burning (DemonPool): charred stone with fire in its fissures, embers that come and go and a
// rim eaten unevenly into the ground, no drawn line. The same values as demon_ring.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 rim_color : source_color = vec4(0.72, 0.07, 0.32, 0.9);
uniform vec4 fill_color : source_color = vec4(0.05, 0.01, 0.04, 0.62);
uniform vec4 hot_color : source_color = vec4(1.0, 0.7, 0.8, 1.0);
uniform float rim_width : hint_range(0.01, 0.6) = 0.2;
uniform float speed = 1.0;
// How much of the noise there is on a metre.
uniform float detail = 0.17;
// Set per mesh (DemonPool): half the angle of a cone, in radians; length over width of a band, 0 for none.
uniform float half_arc : hint_range(0.0, 3.1416) = 3.1416;
uniform float strip = 0.0;

varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float depth = 0.96 - r;
	if (half_arc < 3.14) {
		float off = half_arc - abs(atan(p.x, p.y));
		depth = min(depth, r * sin(clamp(off, -1.5708, 1.5708)));
	}
	if (strip > 0.0) {
		depth = min(0.96 - abs(p.x), (1.0 - abs(p.y)) * strip);
	}
	float rough = billow(ground * detail);
	float fine = puff(ground * detail * 2.6);
	depth += (rough - 0.55) * 0.22 + (fine - 0.55) * 0.1;
	float inside = smoothstep(0.0, 0.16, depth);
	// Embers wander over it: a slow tide of heat under the char.
	float tide = billow(ground * detail * 0.6 + vec2(TIME * 0.02, -TIME * 0.03) * speed);
	float vein = smoothstep(0.8, 1.0, wisp(ground * detail * 0.8 + (rough - 0.5) * 0.12)) * smoothstep(0.45, 0.95, tide) * 0.75;
	float rim = smoothstep(0.0, 0.05, depth) * (1.0 - smoothstep(0.03, rim_width, depth)) * (0.35 + 0.75 * tide) * (0.5 + 0.7 * fine);
	float hot = clamp(vein + rim, 0.0, 1.0);
	vec3 light = rim_color.rgb * hot * 1.15 + hot_color.rgb * pow(hot, 5.0) * 0.3 + rim_color.rgb * 0.07 * tide;
	ALBEDO = (fill_color.rgb * fill_color.a * (0.4 + 0.8 * fine) + light) * inside;
	ALPHA = inside * max(fill_color.a * (0.7 + 0.3 * fine), hot * 0.6);
}
