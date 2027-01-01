shader_type canvas_item;
render_mode unshaded;

#include "res://art/shaders/cell_noise.gdshaderinc"

// A scrap of the same parchment as worn_parchment.gdshader, torn off all round, and its shadow on the map.
// The scrap and the whole sheet, in the units of the drawing.
uniform vec4 note;
uniform vec2 sheet_size;
uniform vec4 paper : source_color;
uniform sampler2D fibers : source_color, repeat_enable, filter_linear;

const float LEAN = -0.022;

// A split that runs in from an edge and tapers. Negative inside it.
float rip(vec2 p, float width, float depth, float slant) {
	return max(abs(p.x + p.y * slant) - width * (1.0 - p.y / depth), p.y - depth);
}

// How far a point lies inside the torn edge.
float inside(vec2 at) {
	vec2 half_size = note.zw * 0.5;
	vec2 p = at - note.xy - half_size;
	p += vec2(-p.y, p.x) * LEAN;
	float coarse = value_noise(at * 0.012 + 31.0);
	float bite = value_noise(at * 0.047 + 7.0);
	float tooth = value_noise(at * 0.19);
	vec2 edge = half_size - abs(p);
	// The corners went first.
	float torn = min(min(edge.x, edge.y), (edge.x + edge.y) * 0.72 - 20.0);
	torn -= 26.0 * coarse + 15.0 * bite + 7.0 * tooth;
	vec2 wander = vec2((bite - 0.5) * 22.0 + (tooth - 0.5) * 9.0, 0.0);
	torn = min(torn, rip(vec2(p.x + 262.0, p.y + half_size.y) + wander, 24.0, 78.0, 0.4));
	torn = min(torn, rip(vec2(p.x - 214.0, half_size.y - p.y) + wander, 30.0, 92.0, -0.45));
	return torn;
}

void fragment() {
	vec2 at = SCREEN_UV * sheet_size;
	float torn = inside(at);
	if (torn < 0.0) {
		float shade = 0.5 * smoothstep(-20.0, 26.0, inside(at - vec2(9.0, 15.0)));
		COLOR = vec4(0.12, 0.055, 0.025, shade);
	} else {
		float blot = value_noise(at * 0.03 + 11.0);
		float grain = value_noise(at * 0.56);
		// Turned, so its fibres do not run on into the map's.
		vec3 color = mix(paper.rgb, texture(fibers, at.yx / 640.0).rgb, 0.30 + 0.2 * blot) * 1.06;
		float stain = (1.0 - smoothstep(0.0, 74.0, torn + (blot - 0.5) * 50.0)) * 0.42;
		color *= 1.0 - vec3(0.46, 0.64, 0.85) * stain;
		color *= 1.0 + (grain - 0.5) * 0.09;
		// One old fold, then the bare fibres and the dark line of the tear.
		float fold = at.x - note.x - note.z * 0.67 + (at.y - note.y) * 0.05;
		color *= 1.0 + 0.09 * exp(-abs(fold + 2.0) * 0.25) - 0.11 * exp(-abs(fold - 3.0) * 0.13);
		color = mix(vec3(0.98, 0.90, 0.74), color, smoothstep(3.0, 11.0 + 6.0 * grain, torn));
		color = mix(vec3(0.33, 0.16, 0.07), color, smoothstep(0.0, 3.5, torn));
		COLOR = vec4(color, 1.0);
	}
}
