shader_type spatial;
// The pool the water leaves: clear blue water with a web of light drifting over it and a rim of foam,
// on a flat square. Its edge is the edge the surge ends on (the same uneven
// outline, the same foam line), so the pool takes over from the spilled water without a seam. game_time moves the
// light, so they hold on Pause.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.88, 0.96, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.3, 0.62, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.05, 0.27, 0.66, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform float wobble = 0.04;
uniform float reach = 0.93;
uniform float fill = 0.5;
uniform float web_strength = 0.75;
uniform float rim_strength = 0.75;
uniform float game_time = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float t = game_time;
	vec2 drift = vec2(sin(p.y * 5.0 + t * 1.1), cos(p.x * 5.0 - t * 0.9)) * 0.02;
	float web = texture(matter, p * 0.55 + drift + vec2(t * 0.03, t * 0.02)).g * texture(matter, p * 0.4 - drift - vec2(t * 0.025, t * 0.035)).g;
	web = smoothstep(0.08, 0.6, web);
	float ang = atan(p.y, p.x);
	float edge = reach * (1.0 + wobble * sin(ang * 7.0 + 9.0) + wobble * 0.6 * sin(ang * 13.0 - 7.0));
	float disc = smoothstep(edge, edge - 0.04, r);
	float rim = exp(-pow((r - edge + 0.03) / 0.05, 2.0));
	// Deeper towards the middle; light and foam lie on top of the water.
	vec3 water = mix(glow_color.rgb, deep_color.rgb, smoothstep(edge, edge * 0.35, r));
	float bright = clamp(web * web_strength + rim * rim_strength, 0.0, 1.0);
	float a = clamp(fill + bright * 0.6, 0.0, 1.0) * disc * fade;
	ALBEDO = mix(water, core_color.rgb, bright) * a;
	ALPHA = a;
}
