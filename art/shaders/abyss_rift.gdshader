shader_type spatial;
// Broken ground (AbyssRupture): a jagged crack laid out as a mesh. UV.x is the second it opens at, UV.y runs across it.
// Black soot outside, red-hot inside, cooling to a dull glow before it closes.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
uniform float hot_width : hint_range(0.05, 1.0) = 0.42;
uniform float open_time = 0.06;
// Set by the script: seconds since the blow, seconds it glows, and the whole life.
uniform float age = 0.0;
uniform float smoulder = 1.0;
uniform float life = 1.5;

void fragment() {
	float since = age - UV.x;
	if (since < 0.0) {
		discard;
	}
	float opened = clamp(since / open_time, 0.0, 1.0);
	float left = clamp((life - age) / 0.4, 0.0, 1.0);
	float off = abs(UV.y - 0.5) * 2.0;
	float heat = 1.0 - clamp(age / smoulder, 0.0, 1.0);
	float wide = hot_width * opened * mix(0.35, 1.0, heat);
	float body = (1.0 - smoothstep(0.7, 1.0, off / max(opened, 0.01)));
	float hot = 1.0 - smoothstep(wide * 0.55, wide + 0.001, off);
	float white = (1.0 - smoothstep(0.0, wide * 0.6 + 0.001, off)) * smoothstep(0.55, 1.0, heat);
	vec3 color = mix(ink_color.rgb * 0.5, glow_color.rgb * mix(0.45, 1.7, heat), hot);
	ALBEDO = mix(color, core_color.rgb, white);
	ALPHA = body * mix(0.8, 1.0, hot) * left;
}
