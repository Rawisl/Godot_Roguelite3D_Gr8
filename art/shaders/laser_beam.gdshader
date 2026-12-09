shader_type spatial;
// Burst at the laser pillar's orb: a white-hot core inside a coloured glow, with streaks
// running across it.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 glow_color : source_color = vec4(0.6, 0.48, 1.0, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float streak_speed = 6.0;
uniform float streak_count = 8.0;

void fragment() {
	// The side facing the camera is the brightest.
	float facing = abs(dot(NORMAL, VIEW));
	float core = pow(facing, 6.0);
	float glow = pow(facing, 1.5);
	float streak = 0.75 + 0.25 * sin((UV.y * streak_count + TIME * streak_speed) * 6.2831853);
	ALBEDO = glow_color.rgb * glow * streak * 1.6 + vec3(1.0) * core * 1.2;
	ALPHA = clamp(glow * fade, 0.0, 1.0);
}
