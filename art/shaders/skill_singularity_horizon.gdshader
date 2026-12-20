shader_type spatial;
// Event horizon of the Arcane Singularity: a fresnel shell over the black core that glows violet at its
// outline and white-hot at the very edge. The same shader draws the wide soft halo and the white-violet
// flash shell at the end. SingularityFx sets game_time, strength and fade.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_add;

// Colours: the hot edge, and the violet it falls off into.
uniform vec4 inner_color : source_color = vec4(1.0, 0.92, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.6, 0.2, 1.0, 1.0);
// Higher power is a thinner outline.
uniform float power = 2.6;
uniform float strength = 1.6;
// Pulses of the outline per second, and how deep they go.
uniform float pulse_rate = 0.7;
uniform float pulse_depth = 0.18;
uniform float game_time = 0.0;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: no pulse.
uniform float flicker = 1.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(max(1.0 - facing, 0.0001), power);
	float pulse = 1.0 + pulse_depth * flicker * sin(game_time * pulse_rate * TAU);
	vec3 col = mix(outer_color.rgb, inner_color.rgb, pow(max(rim, 0.0001), 2.2));
	// Capped, so a bad value in one of the factors cannot flood the screen.
	ALBEDO = clamp(col * rim * strength * pulse * fade, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
