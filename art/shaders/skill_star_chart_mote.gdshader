shader_type spatial;
// A waiting star of Star Chart: a small, dim point of light with a thin cross glint that blinks slowly, drawn from one
// multimesh of quads that face the camera. An instance's custom data is (fade, phase, 0, 0): fade 0 to 1 dims the
// star as its time runs out and phase offsets its blink so the stars do not blink together. Added to what is
// behind. game_time comes from the effect, so it holds on Pause; `flicker` 0 (Reduce flashing) keeps it steady.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 star_color : source_color = vec4(0.42, 0.62, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform float brightness : hint_range(0.0, 2.0) = 0.6;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 centre_world = MODEL_MATRIX[3].xyz;
	v_custom = INSTANCE_CUSTOM;
	vec4 centre = VIEW_MATRIX * vec4(centre_world, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(VERTEX.xy * scale.xy, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float dot_glow = exp(-r * r * 12.0);
	float glint = (exp(-abs(p.x) * 20.0) * exp(-abs(p.y) * 3.5) + exp(-abs(p.y) * 20.0) * exp(-abs(p.x) * 3.5)) * 0.6;
	float blink = 0.7 + 0.3 * sin(game_time * 1.7 + v_custom.y * 6.2831);
	blink = mix(0.85, blink, flicker);
	vec3 colour = mix(star_color.rgb, core_color.rgb, dot_glow * 0.6) * (dot_glow + glint) * blink * clamp(v_custom.x, 0.0, 1.0);
	ALBEDO = clamp(colour * brightness, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
