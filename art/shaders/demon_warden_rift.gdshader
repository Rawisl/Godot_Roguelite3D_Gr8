shader_type spatial;
// The gate of a Portal Warden, from the first tear of its channel to the open portal: a crack that widens into a
// ragged gate with light turning in it. One shape for both, so the channel ends in the very portal it opens. Upright quad.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.96, 0.86, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.62, 0.2, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.14, 1.0);
// Set by the script: how far open it is, its own clock, and how far round the rim the pulse of a gate just opened is
// (1 when it is over).
uniform float share = 1.0;
uniform float clock = 0.0;
uniform float fade = 1.0;
uniform float pulse = 1.0;
// Half its width and height when open, in halves of the quad.
uniform float open_width : hint_range(0.1, 1.0) = 0.8;
uniform float open_height : hint_range(0.1, 1.0) = 0.86;
// How ragged its edge is, and how fast the light in it turns.
uniform float ragged : hint_range(0.0, 0.4) = 0.13;
uniform float speed = 1.6;

float saw(float x) {
	return abs(fract(x) - 0.5) * 2.0;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float tall = mix(0.3, open_height, smoothstep(0.0, 0.5, share));
	float wide = mix(0.04, open_width, share * share);
	// While it is thin the whole crack runs zigzag; the wider it is, the more only its edge is torn.
	float zigzag = (saw(p.y * 2.3 + 0.2) - 0.5) * 0.12 * (1.0 - share);
	vec2 q = vec2((p.x + zigzag) / wide, p.y / tall);
	float turn = atan(q.y, q.x) / 6.2831853 + 0.5;
	float torn = saw(turn * 9.0 + 0.15) * 0.6 + saw(turn * 23.0) * 0.4;
	torn += 0.25 * sin(turn * 37.699 + clock * 3.0);
	float r = length(q) / (1.0 - ragged * torn);
	float hole = 1.0 - smoothstep(0.9, 0.94, r);
	// The rim keeps its breadth in metres, however thin the gate.
	float breadth = 0.13 / max(wide, 0.18);
	float rim = smoothstep(1.0 - breadth, 0.96, r) * (1.0 - smoothstep(0.98, 1.0 + breadth * 0.6, r));
	// Two rings of light turn against each other round a dark middle.
	float way = step(0.55, r) * 2.0 - 1.0;
	float arms = pow(0.5 + 0.5 * sin(turn * 18.849556 + r * 7.0 - clock * speed * way), 3.0);
	float swirl = arms * smoothstep(0.2, 0.85, r) * hole * smoothstep(0.15, 0.6, share);
	float behind = pulse - turn;
	float run = step(0.0, behind) * (1.0 - smoothstep(0.0, 0.3, behind)) * rim * (1.0 - step(1.0, pulse));
	vec3 color = mix(ink_color.rgb * 0.5, glow_color.rgb, clamp(rim + swirl * 0.85, 0.0, 1.0));
	ALBEDO = mix(color, core_color.rgb, clamp(smoothstep(0.55, 1.0, rim) * 0.7 + run, 0.0, 1.0));
	ALPHA = max(hole * 0.94, rim) * fade;
}
