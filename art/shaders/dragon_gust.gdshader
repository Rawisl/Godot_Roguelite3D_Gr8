shader_type spatial;
// Wind thrown ahead by the wings of the Black Dragon (DragonGust): a low arched fan, on which fronts of
// air run outward one behind the other, torn into streaks. UV.x across the fan, UV.y from the wings to the end.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.78, 0.44, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.02, 0.13, 1.0);
uniform float fronts = 3.0;
uniform float most : hint_range(0.0, 1.0) = 0.62;
// Set by the script: 0 to 1 as it runs out.
uniform float share = 0.0;
uniform float seed = 0.0;

uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float run = share * 1.7;
	// Bent back at its sides, as a front of air is.
	float at = UV.y + across * across * 0.16;
	// Drawn out along the way it blows.
	float streak = texture(noise_map, vec2(UV.x * 2.6 + seed, UV.y * 0.28 - share * 0.7)).r;
	float fine = texture(noise_map, vec2(UV.x * 6.0 - seed, UV.y * 0.5 - share * 1.4)).a;
	float wave = 0.0;
	float rim = 0.0;
	for (float i = 0.0; i < 3.0; i += 1.0) {
		float behind = run - i * 0.24 - at + (streak - 0.5) * 0.09;
		float strength = 1.0 - i * 0.25;
		wave = max(wave, smoothstep(0.0, 0.015, behind) * (1.0 - smoothstep(0.02, 0.28, behind)) * strength);
		rim = max(rim, smoothstep(0.0, 0.01, behind) * (1.0 - smoothstep(0.0, 0.06, behind)) * strength);
	}
	float body = smoothstep(0.35, 0.8, streak * 0.55 + fine * 0.45 + rim * 0.3);
	vec3 air = mix(mix(ink_color.rgb, glow_color.rgb, 0.4), vec3(0.8, 0.74, 0.92), 0.35 + 0.4 * streak);
	ALBEDO = mix(air, core_color.rgb, rim * fine);
	ALPHA = wave * body * most * (1.0 - smoothstep(0.7, 1.0, across)) * (1.0 - smoothstep(0.7, 1.0, share)) * smoothstep(0.0, 0.12, UV.y);
}
