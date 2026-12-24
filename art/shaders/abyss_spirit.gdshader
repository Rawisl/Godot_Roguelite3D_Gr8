shader_type spatial;
// A great beast as nothing but force (the dragon the Demon Lord calls): dark inside with burning edges. Its body winds
// from side to side behind its head as it flies, streaming back in smoke. It gathers out of wisps and comes apart into them.
render_mode unshaded, blend_premul_alpha, cull_back, shadows_disabled, fog_disabled, world_vertex_coords;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 fill_color : source_color = vec4(0.09, 0.02, 0.17, 1.0);
uniform vec4 rim_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.7;
uniform float rim_power = 1.3;
uniform float burn : hint_range(0.0, 3.0) = 1.2;
uniform float flakes = 1.6;
// Metres it winds to each side, how many bends to a metre, and how fast they run back along it.
uniform float wind = 0.9;
uniform float bends = 0.55;
uniform float wind_speed = 7.0;
// Set by the script: where it is and which way it flies, seconds, 0 to 1 as it gathers.
uniform vec3 middle = vec3(0.0);
uniform vec3 way = vec3(0.0, 0.0, 1.0);
uniform float clock = 0.0;
uniform float fade = 1.0;

varying vec3 at;

void vertex() {
	float back = 2.5 - dot(VERTEX - middle, way);
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	float much = smoothstep(0.0, 6.0, back);
	at = VERTEX - middle;
	VERTEX += side * sin(back * bends - clock * wind_speed) * wind * much;
	VERTEX.y += cos(back * bends - clock * wind_speed) * wind * 0.35 * much;
}

void fragment() {
	// Smoke that runs back along it, laid round its body.
	float back = 2.5 - dot(at, way);
	vec3 side = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	vec2 skin = vec2(back * 0.075 * flakes - clock * 0.55, atan(at.y - 1.5, dot(at, side)) * 0.32);
	float roll = billow(skin);
	float strand = wisp(vec2(skin.x * 1.7, skin.y * 2.3 + roll * 0.15)) * 0.6 + roll * 0.4;
	float far = smoothstep(1.0, 11.0, back);
	float left = strand + 0.35 - far * 0.55 - (1.0 - fade) * 1.4;
	if (left < 0.02) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float seen = smoothstep(0.02, 0.4, left);
	float fire = clamp(rim * (0.55 + strand * 0.8) + smoothstep(0.72, 1.0, strand) * 0.55, 0.0, 1.0);
	ALBEDO = (fill_color.rgb * (0.5 + strand) * fill_alpha + rim_color.rgb * burn * fire) * seen;
	ALPHA = clamp(fill_alpha + rim * 0.2, 0.0, 1.0) * seen;
}
