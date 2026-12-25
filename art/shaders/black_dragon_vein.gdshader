shader_type spatial;
// Light under the hide of the Black Dragon (its meshes Veins, Ridge, Claws and Maw): pulses that run along uv.x, from
// the shoulder to the tips of a wing, from the skull to the tail, from the wrist to the claw. Nothing while power is 0.
render_mode unshaded, blend_mix, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(0.78, 0.44, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.02, 0.13, 1.0);
// Pulses along the whole way, and ways a second one runs.
uniform float pulses = 2.0;
uniform float pace = 1.3;
// How much of it glows between two pulses.
uniform float ember : hint_range(0.0, 1.0) = 0.3;
// Set by the script.
uniform float power = 0.0;
uniform float clock = 0.0;

void fragment() {
	float at = fract(UV.x * pulses - clock * pace);
	// Sharp in front, a long tail behind.
	float pulse = smoothstep(0.0, 0.75, at) * (1.0 - smoothstep(0.92, 1.0, at));
	float lit = clamp(mix(ember, 1.0, pulse) * power, 0.0, 1.4);
	float edge = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.7);
	ALBEDO = mix(glow_color.rgb * 1.25, core_color.rgb, smoothstep(0.55, 1.1, lit * edge));
	ALPHA = clamp(lit * mix(0.35, 0.95, edge), 0.0, 1.0);
}
