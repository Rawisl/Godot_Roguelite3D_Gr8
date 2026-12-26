shader_type spatial;
// The ribbon behind what a passive card sends out (PassiveRibbon). UV.x from the head, 0, to the end, 1; UV.y across. A bright heart that
// thins out, with its own pattern (`channel` of passive_matter) running back along it and tearing its end.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.9, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.3, 0.7, 1.0, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform vec3 channel = vec3(0.0, 0.0, 1.0);
uniform vec2 tile = vec2(1.2, 0.6);
uniform float flow = 1.8;
uniform float brightness = 0.9;
uniform float game_time = 0.0;

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float pattern = dot(texture(matter, UV * tile + vec2(-game_time * flow, 0.0)).rgb, channel);
	float left = 1.0 - UV.x;
	float body = smoothstep(1.0, 0.2, across) * smoothstep(UV.x - 0.15, UV.x + 0.3, pattern + left * 0.45);
	float heart = exp(-across * across * 14.0) * left * left;
	ALBEDO = clamp((glow_color.rgb * body * left + core_color.rgb * heart * 0.8) * COLOR.a * brightness, vec3(0.0), vec3(3.0));
}
