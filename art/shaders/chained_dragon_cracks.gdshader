shader_type spatial;
// Light in the cracks of the Chained Dragon's hide and along its horns. UV.x runs along a crack, UV.y across it.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform vec4 ink_color : source_color = vec4(0.1, 0.05, 0.04, 1.0);
// Set per mesh: 0 for dark cracks, 1 for bright ones, up to 2 as it gathers all it has; and seconds.
uniform float power = 0.3;
uniform float clock = 0.0;
// 1 on a horn: no crack, but veins of heat that climb it from its root.
uniform float along_horn = 0.0;

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	// What burns in there moves.
	float beat = 0.75 + 0.25 * sin(UV.x * 14.0 - clock * 3.0) * sin(UV.x * 5.0 + clock * 1.7);
	float hot = clamp(power * beat, 0.0, 2.0);
	float body = 1.0 - smoothstep(0.55, 1.0, across);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, smoothstep(0.05, 0.5, hot));
	color = mix(color, core_color.rgb, (1.0 - smoothstep(0.0, 0.25 + 0.4 * hot, across)) * smoothstep(0.35, 1.1, hot));
	ALBEDO = color * (1.0 + 0.35 * max(hot - 1.0, 0.0));
	ALPHA = body * mix(0.7, 1.0, min(hot, 1.0));
	if (along_horn > 0.5) {
		// Veins of fire under the horn, brightest at its root.
		float climbed = smoothstep(0.0, 0.45, power * 0.95 - UV.x);
		float cloud = texture(noise_texture, vec2(UV.x * 0.5, UV.y * 0.5 + clock * 0.01)).r;
		float vein = 1.0 - smoothstep(0.02, 0.09, abs(cloud - 0.5));
		float beat = 0.8 + 0.2 * sin(UV.x * 9.0 - clock * 7.0);
		ALBEDO = mix(glow_color.rgb, core_color.rgb, vein * (1.0 - UV.x) * 0.8);
		ALPHA = climbed * vein * beat * mix(1.0, 0.35, UV.x) * min(power, 1.0);
	}
}
