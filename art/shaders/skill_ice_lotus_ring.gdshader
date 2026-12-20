shader_type spatial;
// The thin ring Ice Lotus lays on the ground at the reach of the next layer: one flat quad `half_m` metres from
// its centre to each edge, with a line `line_m` wide whose outer edge is exactly `ring_m` metres out (the reach of
// the layer that will open), so the line sits on the edge of the hit. A faint lit band just inside it and a slow
// pulse show it is waiting. `fade` dims it and game_time comes from the effect, so it holds on Pause; `flicker` 0
// (Reduce flashing) keeps the pulse still.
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

void fragment() {
	float d = length((UV * 2.0 - 1.0) * half_m);
	float inside = ring_m - d;
	float line = smoothstep(-0.01, 0.0, inside) * (1.0 - smoothstep(line_m - 0.01, line_m, inside));
	float band = smoothstep(line_m, line_m + 0.02, inside) * (1.0 - smoothstep(line_m, band_m, inside));
	float pulse = 1.0 + 0.2 * sin(game_time * 4.0) * flicker;
	vec3 col = mix(ring_color.rgb, core_color.rgb, line * 0.5);
	ALBEDO = col * pulse;
	ALPHA = clamp(line * 0.9 + band * 0.18, 0.0, 1.0) * fade;
}
