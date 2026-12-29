shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// The dark shell of a demon: smoke that clings to it, thin where one looks straight through it and thick at the rim.
// `torn` from 0 to 1 eats it away in rags.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 smoke_color : source_color = vec4(0.04, 0.02, 0.08, 1.0);
uniform vec4 rim_color : source_color = vec4(0.36, 0.2, 0.58, 1.0);
uniform float thickness : hint_range(0.0, 1.0) = 0.72;
uniform float drift = 0.12;
uniform float torn : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float roll = texture(grain, UV * vec2(2.0, 1.0) + vec2(TIME * drift, TIME * drift * 1.6)).r;
	float curl = texture(grain, UV * vec2(3.0, 2.0) - vec2(TIME * drift * 0.7, -TIME * drift)).r;
	float smoke = roll * 0.6 + curl * 0.4;
	// No hard outline: the last of the rim melts into the air.
	float body = smoothstep(0.1, 0.62, rim) * (1.0 - smoothstep(0.82, 1.0, rim));
	float seen = body * smoothstep(0.2, 0.6, smoke + rim * 0.3);
	seen *= smoothstep(torn - 0.15, torn + 0.15, smoke + 0.2) * (1.0 - torn);
	ALBEDO = mix(smoke_color.rgb, rim_color.rgb, smoothstep(0.45, 0.85, rim) * smoke);
	ALPHA = clamp(seen * thickness, 0.0, 1.0);
}
