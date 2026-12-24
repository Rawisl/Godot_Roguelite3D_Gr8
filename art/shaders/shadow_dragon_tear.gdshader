shader_type spatial;
// Torn space (UmbraTear). UV.x is metres along it, UV.y runs across, UV2.x is 0 at its start and 1 at its end.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
// Share of the half width that is rim.
uniform float rim_share : hint_range(0.02, 0.6) = 0.24;
uniform float glow_strength : hint_range(0.5, 3.0) = 1.5;
// Set by the script.
uniform float length = 10.0;
uniform float seed = 0.0;
uniform float cracked = 1.0;
uniform float ajar = 0.16;
uniform float opened = 0.0;
uniform float closed = 0.0;
uniform float clock = 0.0;

void fragment() {
	float t = UV2.x;
	if (t > cracked) {
		discard;
	}
	float front = opened * 1.15 - t;
	float open = smoothstep(0.0, 0.15, front);
	// It closes toward its middle.
	float left = 1.0 - smoothstep(0.0, 1.0, closed * 1.6 - (1.0 - abs(t - 0.5) * 2.0) * 0.6);
	vec2 at = vec2((UV.y - 0.5) * 0.35 + seed, UV.x * 0.17);
	float thread = texture(smoke_tex, at + vec2(0.0, clock * 0.05)).g;
	float lump = texture(smoke_tex, vec2(UV.x * 0.21 + seed, UV.y * 0.3 + clock * 0.03)).r;
	float side = texture(smoke_tex, vec2(UV.x * 0.23 + seed, step(0.5, UV.y) * 0.37 + clock * 0.06)).r;
	float wide = mix(ajar * (0.5 + side), 1.0, open) * left;
	float off = abs(UV.y - 0.5) * 2.0;
	// The black ends well inside; from there to its side only light in torn threads.
	float black = wide * mix(0.5, 0.42 + 0.4 * side, open) - off;
	float depth = wide * (0.7 + 0.45 * lump) - off;
	if (depth <= 0.0 || wide < 0.01) {
		discard;
	}
	float hole = smoothstep(0.0, 0.05, black);
	float rim = exp(-pow((black - 0.01) / (rim_share * 0.45), 2.0));
	float flare = smoothstep(0.0, wide * 0.6 + 0.01, depth) * smoothstep(0.25, 0.8, thread);
	// What is behind it bends: a web of cracks that slides.
	vec2 q = vec2(UV.x * 0.24 + seed, (UV.y - 0.5) * 0.7) + (lump - 0.5) * 0.12 + clock * vec2(0.03, -0.02);
	float lines = texture(smoke_tex, q).b;
	float passing = exp(-abs(front) * 13.0) * step(0.001, opened) * step(opened, 0.999);
	vec3 color = mix(glow_color.rgb * glow_strength * (0.5 + thread), ink_color.rgb * 0.5 + glow_color.rgb * lines * 0.5 * open, hole);
	color = mix(color, core_color.rgb, clamp(rim * mix(0.3, 0.95, open) * (0.35 + 0.9 * thread) + passing * lump, 0.0, 1.0));
	ALBEDO = color;
	ALPHA = clamp(max(hole, max(rim, flare * 0.75 * open)), 0.0, 1.0);
}
