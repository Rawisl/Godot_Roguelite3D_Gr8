shader_type spatial;
// The stroke of a jaw or a claw (UmbraSlash) on a crescent: threads drawn out along it, white at the edge that cuts, violet
// behind it, torn to black smoke inside. UV.x along the stroke, UV.y 0 on the outer edge to 1 on the inner.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
// Set by the script.
uniform float side = 1.0;
uniform float share = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;

void fragment() {
	float done = side > 0.0 ? UV.x : 1.0 - UV.x;
	float behind = share * 1.03 - done;
	if (behind < 0.0) {
		discard;
	}
	// Long along the stroke, thin across it.
	float thread = texture(smoke_tex, vec2(UV.y * 1.1 + seed, done * 0.5 - share * 0.22)).g;
	float fine = texture(smoke_tex, vec2(UV.y * 2.7 - seed, done * 0.9 - share * 0.4)).g;
	float lump = texture(smoke_tex, vec2(done * 1.3 + seed, UV.y * 0.6)).r;
	float old = clamp(behind * 0.55, 0.0, 1.0) + (1.0 - fade) * 0.9;
	float mass = 0.95 - UV.y * 1.05 + (thread - 0.5) * 1.25 + (lump - 0.5) * 0.7 - old;
	float body = smoothstep(0.0, 0.5, mass);
	float taper = smoothstep(0.0, 0.16, done) * smoothstep(0.0, 0.08, 1.0 - done);
	float lit = smoothstep(0.85, 0.1, UV.y + (fine - 0.5) * 0.7 + old * 0.5);
	vec3 color = mix(ink_color.rgb, glow_color.rgb * (0.7 + fine), lit);
	color = mix(color, core_color.rgb, smoothstep(0.16, 0.0, UV.y + (0.6 - thread) * 0.3) * (1.0 - old));
	color = mix(color, core_color.rgb, smoothstep(0.07, 0.0, behind) * step(share, 0.999) * fine);
	ALBEDO = color;
	ALPHA = body * taper * mix(1.0, 0.75, UV.y);
}
