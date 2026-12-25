shader_type spatial;
// The magic barrier round the middle of the dark point map: a low curtain of light, bright along the
// ground and gone at the top, with slow streaks climbing it. Drawn on the side of a cylinder.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 wall_color : source_color = vec4(0.35, 0.62, 1.0, 0.5);
uniform vec4 line_color : source_color = vec4(0.75, 0.9, 1.0, 0.95);
uniform float streaks = 48.0;
uniform float climb_speed = 0.15;

void fragment() {
	// The side of a CylinderMesh takes the upper half of its UV: 0 at the top, 0.5 at the ground.
	float up = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);
	float streak = 0.5 + 0.5 * sin(UV.x * TAU * streaks + sin((up - TIME * climb_speed) * TAU) * 1.5);
	float curtain = pow(1.0 - up, 2.0) * mix(0.45, 1.0, streak);
	float line = smoothstep(0.05, 0.0, up);
	ALBEDO = mix(wall_color.rgb, line_color.rgb, line);
	ALPHA = max(curtain * wall_color.a, line * line_color.a);
}
