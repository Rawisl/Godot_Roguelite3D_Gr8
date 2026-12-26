shader_type spatial;
// The ground a pillar keeps safe from what the Demon Lord sends out: a cool strip that starts at the stone and fades out
// away from him, with arrows that run in to it. Laid on a flat square; the stone is at its -Z end.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 fill_color : source_color = vec4(0.05, 0.16, 0.34, 0.85);
uniform vec4 line_color : source_color = vec4(0.45, 0.85, 1.0, 1.0);
// Metres long and wide.
uniform vec2 size = vec2(2.2, 6.0);
uniform float fade = 1.0;
uniform float clock = 0.0;

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y);
	float out_there = 1.0 - smoothstep(0.35, 1.0, UV.y);
	float side = size.x * 0.5 - abs(p.x);
	float rim = 1.0 - smoothstep(0.05, 0.1, abs(side - 0.07));
	float arrow = fract((p.y - abs(p.x) * 0.7 + clock * 1.6) / 1.5);
	float mark = smoothstep(0.0, 0.05, arrow) * (1.0 - smoothstep(0.14, 0.2, arrow)) * smoothstep(0.3, 0.4, side);
	float light = max(rim, mark * 0.7);
	ALBEDO = mix(fill_color.rgb, line_color.rgb, light);
	ALPHA = mix(fill_color.a, line_color.a, light) * out_there * fade;
}
