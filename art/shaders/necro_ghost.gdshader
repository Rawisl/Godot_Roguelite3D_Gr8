shader_type spatial;
// A phantom of an earlier boss: a see-through violet body with a bright ink-edged rim and bands
// drifting up it, so it reads as a spirit and not as a purple copy of the boss.
render_mode unshaded, blend_mix, cull_back, shadows_disabled, depth_draw_never;

uniform vec4 body_color : source_color = vec4(0.42, 0.2, 0.86, 1.0);
uniform vec4 rim_color : source_color = vec4(0.85, 0.74, 1.0, 1.0);
uniform float body_alpha : hint_range(0.0, 1.0) = 0.42;
// The fade of the whole phantom; NecroPhantom drives it.
uniform float alpha : hint_range(0.0, 1.0) = 1.0;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float band = step(0.72, fract(world_y * 1.6 - TIME * 1.4));
	vec3 color = mix(body_color.rgb, body_color.rgb * 1.35, band);
	float edge = step(0.55, rim);
	color = mix(color, rim_color.rgb, edge);
	ALBEDO = color;
	ALPHA = clamp(max(body_alpha + band * 0.12, edge * 0.9) * alpha, 0.0, 1.0);
}
