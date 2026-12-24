shader_type spatial;
// Laid over a unit that Ma Kiếm called up or turned, on top of its own look: a black green that covers most of its
// colours, and a bright green light along its outline, so nobody takes it for an enemy.
render_mode unshaded, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 ink_color : source_color = vec4(0.01, 0.06, 0.028, 1.0);
uniform vec4 light_color : source_color = vec4(0.22, 0.95, 0.36, 1.0);
uniform float ink_cover : hint_range(0.0, 1.0) = 0.84;
uniform float rim_power = 2.4;
uniform float rim_gain = 1.3;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	// A little light on what faces the camera keeps the shape of the body readable under the cover.
	ALBEDO = ink_color.rgb * mix(0.55, 1.5, facing) * ink_cover + light_color.rgb * rim * rim_gain;
	ALPHA = clamp(ink_cover + rim * 0.3, 0.0, 1.0);
}
