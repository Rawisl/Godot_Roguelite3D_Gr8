shader_type spatial;
// A ring of force running out along the ground, with a gap to stand in: a ragged bright crest, a wake that dims behind it,
// and the whole way of the gap left dark so that it is seen before the ring gets there. Flat quad (elite_wave.gd).
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.62, 0.3, 1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.12, 0.34, 1.0);
uniform vec4 ink_color : source_color = vec4(0.17, 0.02, 0.13, 1.0);
// Metres the crest is wide, and its wake behind it.
uniform float crest = 0.42;
uniform float wake = 1.5;
uniform float strength : hint_range(0.0, 1.0) = 0.95;
// Set by the script.
uniform float reach = 6.0;
uniform float size = 6.8;
uniform float front = 3.0;
uniform float gap_at = 0.0;
uniform float half_gap = 0.55;

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * size;
	float r = length(p);
	float a = atan(p.x, p.y);
	float off = abs(mod(a - gap_at + 3.14159265, 6.2831853) - 3.14159265);
	// Metres to the edge of the gap: the ring curls in there.
	float shut = smoothstep(0.0, 0.5, (off - half_gap) * max(r, 0.5));
	float torn = 0.16 * sin(a * 11.0 + r) + 0.1 * sin(a * 27.0 - r * 2.0);
	float to_front = front + torn - r;
	float edge = smoothstep(-0.12, 0.0, to_front) * (1.0 - smoothstep(crest * 0.4, crest, to_front));
	float tail = step(0.0, to_front) * (1.0 - smoothstep(0.0, wake, to_front));
	tail *= 0.55 + 0.45 * sin(a * 19.0 + sin(r * 3.0) * 1.5);
	float late = 1.0 - smoothstep(0.82, 1.0, front / reach);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, clamp(tail * 1.3, 0.0, 1.0));
	ALBEDO = mix(color, core_color.rgb, edge);
	ALPHA = max(edge, tail * 0.7) * shut * late * strength;
}
