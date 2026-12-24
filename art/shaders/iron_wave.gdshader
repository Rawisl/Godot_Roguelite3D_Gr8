shader_type spatial;
// The front of a heavy blow running over the ground (IronWave): grit whipped up in streaks, a thread of fire in the crest
// that breaks up at once. UV.x is round it, UV.y 0 on the ground to 1 at its crest, UV2.x 0 in front to 1 where its skirt
// ends. The dust it drives goes with it as smoke of its own.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform vec4 ink_color : source_color = vec4(0.1, 0.05, 0.04, 1.0);
uniform vec4 dust_color : source_color = vec4(0.33, 0.27, 0.24, 1.0);
// Set by the script: 0 to 1 over its run, a number of its own, and how much fire is in it.
uniform float share = 0.0;
uniform float own = 0.0;
uniform float fire = 1.0;

void fragment() {
	float left = 1.0 - share;
	// Drawn out along the way it runs.
	float streak = texture(noise_texture, vec2(UV2.x * 0.22 - share * 0.5 + own, UV.x * 5.0)).b;
	float cloud = texture(noise_texture, vec2(UV.x * 3.0 + own, UV2.x * 0.4 - share * 0.35)).r;
	float grain = texture(noise_texture, vec2(UV.x * 17.0, UV2.x * 1.3 - share)).a;
	float dust = smoothstep(0.22, 0.85, streak * 0.6 + cloud * 0.6 + grain * 0.15 - UV2.x * 0.3) * (1.0 - UV2.x * UV2.x) * smoothstep(0.0, 0.6, left);
	float crest = exp(-pow((UV2.x - 0.12) * 6.0, 2.0)) * smoothstep(0.0, 0.7, UV.y);
	float hot = crest * smoothstep(0.22 + share * 0.42, 0.62 + share * 0.3, cloud * 0.55 + grain * 0.3 + streak * 0.35) * fire * smoothstep(0.0, 0.5, left);
	vec3 color = mix(dust_color.rgb * mix(0.55, 1.15, grain), ink_color.rgb, UV2.x * 0.4);
	color = mix(color, glow_color.rgb * 1.2, clamp(hot * 1.8, 0.0, 1.0));
	color = mix(color, core_color.rgb, clamp(hot * 2.0 - 0.9, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = clamp(dust * 0.8 + hot, 0.0, 0.95);
}
