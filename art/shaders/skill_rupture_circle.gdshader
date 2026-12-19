shader_type spatial;
// One layer of the magic matrix Celestial Rupture draws (a flat plane, the layers stacked at different heights): outer and inner rings, a ring of runes turning slowly and
// a six-pointed star. progress (0..1) runs the warning: the circle starts faint and swells in strength, and its
// pulse speeds up toward the strike. fade takes it out. The skill's radius is at 0.95 of the plane's half size.
// game_time moves the runes and the pulse, so they hold on Pause.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.3, 1.0);
uniform float rune_count = 36.0;
uniform float spin_speed = 0.08;
// 1 or -1: which way this layer turns; star_amount 0 hides the six-pointed star on it.
uniform float spin_dir = 1.0;
uniform float star_amount = 1.0;
uniform float line_width = 0.012;
uniform float intensity = 1.0;
uniform float progress = 0.0;
uniform float fade = 1.0;
uniform float game_time = 0.0;


float band(float v, float centre, float width) {
	return smoothstep(width, 0.0, abs(v - centre));
}

// Distance-like value to the edge of a triangle of circumradius rad pointing along angle rot.
float triangle_edge(vec2 p, float rad, float rot) {
	float a = atan(p.y, p.x) - rot;
	float sector = TAU / 3.0;
	float d = cos(floor(0.5 + a / sector) * sector - a) * length(p);
	return abs(d - rad * 0.5);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float spin = game_time * spin_speed * spin_dir * TAU;
	float rings = band(r, 0.95, line_width * 1.6) + band(r, 0.84, line_width) + band(r, 0.46, line_width);
	// Runes: blocks of two lengths round the ring between the two outer lines.
	float cell = fract((ang + spin) / TAU * rune_count);
	float kind = step(0.5, fract(floor((ang + spin) / TAU * rune_count) * 0.37));
	float rune = step(0.2, cell) * step(cell, mix(0.5, 0.8, kind)) * smoothstep(0.855, 0.865, r) * smoothstep(0.935, 0.925, r);
	float star = band(triangle_edge(p, 0.8, spin * 0.5), 0.0, line_width * 1.2) + band(triangle_edge(p, 0.8, spin * 0.5 + 3.14159265), 0.0, line_width * 1.2);
	star *= smoothstep(0.84, 0.8, r) * star_amount;
	float pulse = 0.65 + 0.35 * sin(game_time * (5.0 + progress * 30.0));
	float body = (rings + rune * 0.8 + star * 0.8) * mix(0.35, 1.0, progress) * mix(1.0, pulse, progress);
	float disk = (1.0 - smoothstep(0.93, 0.96, r)) * (0.03 + progress * 0.14);
	float centre = exp(-r * r * 12.0) * progress * progress * 1.3;
	float k = (body + disk + centre) * intensity * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(body * 0.4 + centre, 0.0, 1.0)) * k;
	ALPHA = clamp(k, 0.0, 1.0);
}
