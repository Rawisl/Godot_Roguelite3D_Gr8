shader_type spatial;
// The pool the water leaves: a soft disc with slow light patches drifting over it and a faint rim,
// drawn from a formula on a flat square. Its edge is the edge the surge ends on (the same uneven
// outline, the same foam line), so the pool takes over from the spilled water without a seam. game_time moves the
// patches, so they hold on Pause.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.88, 0.96, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.3, 0.62, 1.0, 1.0);
uniform float wobble = 0.04;
uniform float reach = 0.93;
uniform float fill = 0.16;
uniform float patch_strength = 0.14;
uniform float rim_strength = 0.3;
uniform float game_time = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float t = game_time;
	float wave = sin(p.x * 9.0 + t * 1.3 + sin(p.y * 6.0 + t * 0.9)) * sin(p.y * 9.0 - t * 1.1 + sin(p.x * 5.0 - t * 0.7));
	float patches = pow(0.5 + 0.5 * wave, 3.0);
	float ang = atan(p.y, p.x);
	float edge = reach * (1.0 + wobble * sin(ang * 7.0 + 9.0) + wobble * 0.6 * sin(ang * 13.0 - 7.0));
	float disc = smoothstep(edge, edge - 0.04, r);
	float rim = exp(-pow((r - edge + 0.03) / 0.05, 2.0));
	float a = (fill * disc + patches * patch_strength * disc + rim * rim_strength) * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, patches * 0.5 + rim * 0.5) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
