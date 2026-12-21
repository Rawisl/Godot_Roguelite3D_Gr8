shader_type spatial;
// The rune circle under each pylon of Spirit Line: two thin rings and marks turning round the middle. `gather`
// (0 to 1) draws the light in toward the middle as the pylon comes up, `fade` dims it; game_time comes from the
// effect, so it holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 light_color : source_color = vec4(0.2, 0.75, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
uniform float gather : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;

float line_at(float r, float at, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(r - at));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float cell = fract((a / TAU + game_time * 0.12) * 10.0);
	float marks = step(abs(r - 0.76), 0.08) * step(0.3, cell) * step(cell, 0.65)
			* max(step(abs(r - 0.76), 0.02), step(abs(cell - 0.47), 0.06));
	float rings = line_at(r, 0.94, 0.04) + line_at(r, 0.58, 0.03);
	float at = 0.94 * (1.0 - gather);
	float draw_in = line_at(r, at, 0.1) * step(gather, 0.99);
	float middle = exp(-r * r * 9.0) * gather * 0.7;
	vec3 col = light_color.rgb * (rings * 0.8 + marks) + core_color.rgb * (draw_in + middle);
	ALBEDO = col * fade * (1.0 - step(1.0, r));
	ALPHA = 1.0;
}
