shader_type spatial;
// A soul torn out of its spot (LordSoul): a warped face with hollow eyes and a mouth held open, its body a tail of smoke
// behind it. One quad turned to the camera with its head the way it flies.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform vec4 core_color : source_color = vec4(0.96, 0.86, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.62, 0.2, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.14, 1.0);
// Metres long and wide.
uniform vec2 size = vec2(2.4, 1.15);
// Set by the script: where it is, which way it flies, 1 to 0 as it goes, how far it is pressed together, seconds.
uniform vec3 middle = vec3(0.0);
uniform vec3 way = vec3(0.0, 0.0, 1.0);
uniform float fade = 1.0;
uniform float pressed = 0.0;
uniform float clock = 0.0;

void vertex() {
	vec3 look = normalize(CAMERA_POSITION_WORLD - middle);
	vec3 along = way - look * dot(way, look);
	along = length(along) > 0.01 ? normalize(along) : vec3(0.0, 1.0, 0.0);
	vec3 side = cross(look, along);
	vec2 now = size * vec2(mix(1.0, 0.25, pressed), mix(1.0, 0.45, pressed));
	VERTEX = middle + along * (UV.x - 0.78) * now.x + side * (UV.y - 0.5) * now.y;
}

float oval(vec2 p, vec2 at, vec2 wide) {
	return 1.0 - smoothstep(0.75, 1.1, length((p - at) / wide));
}

void fragment() {
	// x from the tail to the crown of the head, y across.
	vec2 p = vec2(UV.x, UV.y - 0.5);
	p.y += sin(p.x * 9.0 + clock * 7.0) * 0.09 * (1.0 - smoothstep(0.3, 0.8, p.x));
	float roll = billow(vec2(p.x * 0.42 - clock * 0.4, p.y * 0.5));
	float smoke = wisp(vec2(p.x * 0.5 - clock * 0.62, p.y * 0.9 + roll * 0.15)) * 0.55 + roll * 0.45;
	// A long skull, drawn out behind into rags of smoke; no edge anywhere but round the hollows.
	float girth = mix(0.1, 0.42, smoothstep(0.0, 0.74, p.x)) * sqrt(max(1.0 - pow(max((p.x - 0.74) / 0.26, 0.0), 2.0), 0.0));
	float inside = 1.0 - abs(p.y) / max(girth, 0.001);
	float head = smoothstep(0.38, 0.72, p.x);
	float thick = inside * 1.1 + (smoke - 0.55) * mix(1.5, 0.75, head) - (1.0 - smoothstep(0.0, 0.5, p.x)) * 0.45;
	float seen = smoothstep(0.0, 0.55, thick) * fade;
	float hollow = max(oval(p, vec2(0.8, 0.15), vec2(0.075, 0.08)), oval(p, vec2(0.8, -0.13), vec2(0.06, 0.09)));
	hollow = max(hollow, oval(p, vec2(0.6, 0.02 + 0.02 * sin(clock * 5.0)), vec2(0.13, 0.085)));
	hollow *= smoothstep(0.25, 0.6, smoke + 0.25);
	// Light gathers along its brow and round the hollows; the rest of it is hardly there.
	float brow = smoothstep(0.62, 0.95, p.x) * smoothstep(0.0, 0.5, thick) * (1.0 - smoothstep(0.45, 1.0, thick));
	vec3 color = glow_color.rgb * (0.25 + 0.75 * smoke) * mix(0.45, 0.9, head) + core_color.rgb * (brow * 0.55 + pressed * 0.7);
	color = mix(color, ink_color.rgb * 0.3, hollow * 0.92);
	ALBEDO = color * seen;
	ALPHA = seen * mix(0.3, 0.62, max(head * 0.6, hollow));
}
