shader_type spatial;
// Ribbons a rushing body of shadow leaves in the air (UmbraRush). UV.x along, UV.y across, UV2 [which one, 1 on its edge].
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
uniform float wave_height = 0.22;
// Set by the script.
uniform float length = 10.0;
uniform float width = 2.4;
uniform float share = 0.0;
uniform float fade = 1.0;
uniform float clock = 0.0;

varying float first;

float hash(float n) {
	return fract(sin(n * 127.1 + 3.7) * 43758.5453);
}

void vertex() {
	float own = UV2.x;
	first = step(own, 0.001);
	float z = UV.x * length;
	float loose = 1.0 - first;
	// The one in the middle is the body's; the others wave round it, more the longer ago it went by.
	float ago = clamp(share - UV.x, 0.0, 1.0) + (1.0 - fade);
	float aside = (hash(own) - 0.5) * width * 0.85 * loose;
	float up = mix(1.25, 0.35 + hash(own + 5.0) * 2.4, loose);
	float wave = sin(z * 0.75 - clock * 9.0 + own * 37.0) * wave_height * (0.4 + ago * 2.0);
	float half_wide = mix(0.1 + 0.22 * hash(own + 9.0), width * 0.3, first) * smoothstep(0.0, 0.3, UV.x) * mix(0.25, 1.0, fade);
	float across = (UV.y - 0.5) * 2.0 * half_wide;
	VERTEX = vec3(aside + mix(across, wave, UV2.y), up + mix(wave, across, UV2.y), z);
}

void fragment() {
	float off = abs(UV.y - 0.5) * 2.0;
	float z = UV.x * length;
	float thread = texture(smoke_tex, vec2(UV.y * 0.5 + UV2.x * 3.0, z * 0.07 - clock * 0.5)).g;
	float lump = texture(smoke_tex, vec2(z * 0.12 - clock * 0.7, UV.y * 0.4 + UV2.x * 2.0)).r;
	float old = (1.0 - fade) * 1.25 + (share - UV.x) * 0.25;
	float mass = 1.0 - off * 0.85 + (thread - 0.5) * 0.9 + (lump - 0.6) * 0.8 - old;
	vec3 color = mix(ink_color.rgb, glow_color.rgb * 1.3, smoothstep(0.35, 0.95, mass * 0.6 + thread * 0.5));
	ALBEDO = mix(color, core_color.rgb, smoothstep(0.95, 1.4, mass * 0.7 + thread * 0.75) * fade);
	ALPHA = smoothstep(0.05, 0.45, mass) * step(UV.x, share) * mix(0.75, 0.9, first);
}
