shader_type spatial;
// The mark over an enemy the closing hit of Eclipse caught: a small eclipsed sun facing the camera, a black
// disc in a thin white gold ring with short flames turning round it. One multimesh of quads; custom data x is
// how strongly it shows, y a phase. game_time comes from the effect.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(1.0, 0.71, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform vec4 dark_color : source_color = vec4(0.13, 0.08, 0.06, 1.0);
uniform float game_time = 0.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(VERTEX.xy * size, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float flame = 0.62 + 0.3 * pow(0.5 + 0.5 * sin(a * 8.0 + game_time * 3.0 + v_custom.y * 6.0), 3.0);
	float disc = 1.0 - smoothstep(0.4, 0.45, r);
	float ring = smoothstep(0.42, 0.47, r) * (1.0 - smoothstep(0.54, 0.6, r));
	float corona = step(0.55, r) * (1.0 - smoothstep(0.55, flame, r));
	vec3 col = mix(ring_color.rgb, core_color.rgb, ring);
	col = mix(col, dark_color.rgb, disc);
	ALBEDO = col;
	ALPHA = clamp(disc * 0.95 + ring + corona * 0.8, 0.0, 1.0) * v_custom.x;
}
