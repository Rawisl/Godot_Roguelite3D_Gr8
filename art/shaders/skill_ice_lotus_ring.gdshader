shader_type spatial;
// The thin ring Ice Lotus lays on the ground at the reach of the next layer: one flat quad `half_m` metres from
// its centre to each edge, with a line `line_m` wide whose outer edge is exactly `ring_m` metres out (the reach of
// the layer that will open), so the line sits on the edge of the hit. A faint lit band just inside it and a slow
// pulse show it is waiting. `fade` dims it and game_time comes from the effect, so it holds on Pause; `flicker` 0
// (Reduce flashing) keeps the pulse still. With `runes` 1 it also draws runes inside the ring and veins that
// carry light slowly from the middle out; `surge` (0 to 1, -1 none) is a band of light running out along
// them as a layer opens.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(0.5, 0.82, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform float ring_m = 2.0;
uniform float half_m = 4.3;
uniform float line_m = 0.07;
uniform float band_m = 0.35;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
uniform float flicker = 1.0;
uniform float runes : hint_range(0.0, 1.0) = 0.0;
uniform float surge = -1.0;

void fragment() {
	float d = length((UV * 2.0 - 1.0) * half_m);
	float inside = ring_m - d;
	float line = smoothstep(-0.01, 0.0, inside) * (1.0 - smoothstep(line_m - 0.01, line_m, inside));
	float band = smoothstep(line_m, line_m + 0.02, inside) * (1.0 - smoothstep(line_m, band_m, inside));
	float pulse = 1.0 + 0.2 * sin(game_time * 4.0) * flicker;
	vec3 col = mix(ring_color.rgb, core_color.rgb, line * 0.5);
	ALBEDO = col * pulse;
	float alpha = line * 0.9 + band * 0.18;
	if (runes > 0.0) {
		vec2 p = (UV * 2.0 - 1.0) * half_m;
		float turn = atan(p.y, p.x + 0.00001) / TAU;
		float share = d / ring_m;
		float cell = fract(turn * 12.0);
		float glyph = step(abs(share - 0.72), 0.1) * step(0.25, cell) * step(cell, 0.65)
				* max(step(abs(share - 0.72), 0.02), step(abs(cell - 0.45), 0.06));
		float spoke = 1.0 - smoothstep(0.02, 0.06, abs(fract(turn * 8.0) - 0.5));
		float flow = pow(fract(share * 2.0 - game_time * 0.5), 3.0);
		float vein = spoke * step(share, 0.95) * (0.2 + 0.6 * flow);
		float run = surge >= 0.0 ? exp(-pow((share - surge) / 0.12, 2.0)) * (1.0 - surge * 0.5) : 0.0;
		float inner = max(glyph * 0.6, vein * 0.55) + run * (0.4 + 0.6 * spoke);
		col = mix(col, core_color.rgb, clamp(run, 0.0, 1.0));
		alpha = max(alpha, inner * runes);
	}
	ALPHA = clamp(alpha, 0.0, 1.0) * fade;
}
