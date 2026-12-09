shader_type spatial;
// Glowing band down the front of the laser pillar's inner column. The mesh is a tube just outside
// the column; only the side facing +Z lights up, brightest in the middle and soft toward both
// edges, and brighter as the pillar charges (glow).
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(0.6, 0.48, 1.0, 1.0);
// 0 idle, 1 about to fire.
uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform float idle_strength = 0.5;
uniform float charged_strength = 3.0;
// Half the angle the band covers around the column, in degrees.
uniform float half_angle = 75.0;

varying float side_angle;

void vertex() {
	side_angle = degrees(atan(VERTEX.x, VERTEX.z));
}

void fragment() {
	float across = clamp(abs(side_angle) / half_angle, 0.0, 1.0);
	float core = 1.0 - smoothstep(0.0, 0.4, across);
	float soft = 1.0 - smoothstep(0.3, 1.0, across);
	// A slow pulse running up the band, faster while charging.
	float pulse = 0.85 + 0.15 * sin((UV.y * 6.0 + TIME * (1.5 + glow * 8.0)) * 6.2831853);
	float strength = mix(idle_strength, charged_strength, glow) * pulse;
	ALBEDO = (color.rgb * soft + mix(color.rgb, vec3(1.0), 0.6) * core * glow) * strength;
	ALPHA = clamp(soft * (0.6 + glow * 0.4), 0.0, 1.0);
}
