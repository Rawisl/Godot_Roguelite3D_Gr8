shader_type spatial;
// The tear a Portal Warden opens while it channels: a thin crack that widens, then swells to a round gate in the last
// moment. Upright quad (demon_mark.gd).
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.62, 0.2, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.14, 1.0);
// Set by the script.
uniform float share = 0.0;
uniform float clock = 0.0;
uniform float fade = 1.0;
// Share of the channel at which it swells.
uniform float swell_at : hint_range(0.0, 1.0) = 0.93;
// Half its width just before that.
uniform float crack_width : hint_range(0.01, 1.0) = 0.22;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float swell = smoothstep(swell_at, 1.0, share);
	float tall = mix(0.25, 0.92, smoothstep(0.0, 0.5, share));
	float wide = mix(mix(0.03, crack_width, share), 0.85, swell);
	// The crack is jagged and its edges waver; the gate is round.
	float jag = (abs(fract(p.y * 2.3 + 0.2) - 0.5) - 0.25) * 0.22 * (1.0 - swell);
	float waver = 0.03 * sin(p.y * 9.0 + clock * 4.0) + 0.02 * sin(p.y * 17.0 - clock * 6.0);
	vec2 q = vec2((p.x + jag + waver * wide * 2.0) / wide, p.y / tall);
	float r = length(q);
	float hole = 1.0 - smoothstep(0.75, 0.95, r);
	float edge_width = mix(0.9, 0.25, clamp(wide * 2.0, 0.0, 1.0));
	float edge = smoothstep(0.65, 0.95, r) * (1.0 - smoothstep(1.0, 1.0 + edge_width, r));
	float swirl = pow(0.5 + 0.5 * sin(atan(q.y, q.x) * 3.0 + r * 7.0 - clock * 3.0), 3.0) * swell * hole * r;
	vec3 color = mix(ink_color.rgb, glow_color.rgb, clamp(edge + swirl, 0.0, 1.0));
	ALBEDO = mix(color, core_color.rgb, smoothstep(0.6, 1.0, edge) * 0.7);
	ALPHA = max(hole * 0.92, edge) * fade;
}
