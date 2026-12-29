shader_type spatial;
// A thin torn wave of heat running outward over a disc one metre in radius.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float run = 0.0;
uniform vec3 deep = vec3(1.0, 0.25, 0.03);
uniform vec3 bright = vec3(1.0, 0.8, 0.45);
varying vec2 spot;
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float angle = atan(spot.y, spot.x) / 6.2831853;
	float torn = texture(noise_map, vec2(angle * 4.0, run * 0.4)).r;
	float back = run - length(spot) - (torn - 0.5) * 0.07;
	float line = smoothstep(-0.012, 0.0, back) * exp(-max(back, 0.0) * 26.0);
	float trail = smoothstep(-0.012, 0.0, back) * exp(-max(back, 0.0) * 7.0) * torn * 0.4;
	float seen = (line + trail) * (1.0 - run * run) * step(length(spot), 1.0);
	ALBEDO = mix(deep, bright, line) * seen;
	ALPHA = seen * 0.6;
}
