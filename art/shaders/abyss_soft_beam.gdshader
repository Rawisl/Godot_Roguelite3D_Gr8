shader_type spatial;
// A thread or the edge of a wing in a soft look (DemonBeam, blade_glow.gd): fire streaming from start to end, thin where it
// is torn, no outline. The same values as demon_beam.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script, in metres of the world.
uniform vec3 start = vec3(0.0);
uniform vec3 end = vec3(0.0, 0.0, 1.0);
uniform float width = 0.34;
uniform float flow = 0.0;
// Metres it sags in the middle, and from one pulse of light to the next.
uniform float sag = 0.25;
uniform float pulse_gap = 1.6;
// The flame reaches this much farther out than the thread is thick.
uniform float wider = 2.4;

varying float along;

void vertex() {
	float share = UV.x;
	vec3 at = mix(start, end, share);
	at.y -= sin(share * 3.14159) * sag;
	vec3 way = end - start;
	along = share * length(way);
	vec3 side = cross(length(way) > 0.01 ? normalize(way) : vec3(0.0, 0.0, 1.0), normalize(CAMERA_POSITION_WORLD - at));
	VERTEX = at + normalize(side + vec3(0.0001)) * (UV.y - 0.5) * width * wider;
}

void fragment() {
	float roll = billow(vec2(along * 0.11 - flow * 0.12, UV.y * 0.35));
	float strand = wisp(vec2(along * 0.16 - flow * 0.2, UV.y * 0.5 + roll * 0.2)) * 0.6 + roll * 0.4;
	float off = abs(UV.y - 0.5 + (roll - 0.5) * 0.35) * 2.0;
	float pulse = smoothstep(0.4, 1.0, fract((along - flow) / pulse_gap));
	float ends = smoothstep(0.0, 0.06, UV.x) * (1.0 - smoothstep(0.9, 1.0, UV.x));
	float heat = (1.0 - off) * 0.95 + (strand - 0.55) * 0.9 + pulse * 0.14 - 0.08;
	float seen = smoothstep(0.0, 0.5, heat) * ends * (1.0 - smoothstep(0.8, 1.0, abs(UV.y - 0.5) * 2.0));
	ALBEDO = burning(clamp(heat, 0.0, 1.0), ink_color.rgb, glow_color.rgb, core_color.rgb) * seen;
	ALPHA = seen * 0.45;
}
