shader_type spatial;
// Shadow that clings to whoever the Shadow Dragon holds (shadow_shroud.gd): a low haze round the body and two bright bands
// wound round it, broken into pieces and see-through, so they read as a bond and not as rope. Drawn on an open cylinder.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.01, 0.05, 1.0);
// Set by the script.
uniform float height = 1.9;
uniform float spin = 0.0;
uniform float fade = 1.0;
// Metres a band is wide, turns it takes from the feet up, and pieces it is broken into for each turn.
uniform float band_width = 0.15;
uniform float turns = 1.3;
uniform float pieces = 5.0;
uniform float haze_alpha : hint_range(0.0, 1.0) = 0.42;

varying vec3 at;

void vertex() {
	at = VERTEX;
	// As it lets go the bands spring outward.
	VERTEX.xz *= 1.0 + (1.0 - fade) * 0.7;
}

// How much of a band is here, and in y how hot it is: brighter where its light runs.
vec2 band(float up, float round_it, float from, float way) {
	float climbed = up * turns;
	float off = fract(round_it * way + from - climbed + spin * 0.15) - 0.5;
	// From round it to across it.
	float gap = abs(off) * height / turns * 0.8;
	float body = 1.0 - smoothstep(band_width * 0.35, band_width * 0.55, gap);
	float piece = smoothstep(0.12, 0.2, abs(fract(up * turns * pieces - spin * 0.5 * way) - 0.5) * 2.0);
	float runs = pow(0.5 + 0.5 * sin(up * 9.0 - spin * 4.0 + from * 6.28), 4.0);
	return vec2(body * piece, runs);
}

void fragment() {
	float up = at.y / height + 0.5;
	float round_it = atan(at.x, at.z) / 6.2831853 + 0.5;
	float smoke = texture(smoke_tex, vec2(round_it * 2.0 + spin * 0.05, up * height * 0.3 - spin * 0.05)).r;
	float thread = texture(smoke_tex, vec2(round_it * 3.0 - spin * 0.04, up * height * 0.2 - spin * 0.09)).g;
	float haze = smoothstep(0.15, 0.6, smoke * 1.25 - up) * haze_alpha;
	vec2 one = band(up, round_it, 0.0, 1.0);
	vec2 two = band(up, round_it, 0.5, -1.0);
	vec2 bond = one.x > two.x ? one : two;
	vec3 color = mix(ink_color.rgb, glow_color.rgb, 0.35 * up);
	ALBEDO = mix(color, mix(glow_color.rgb * 1.3, core_color.rgb, 0.25 + 0.75 * bond.y), bond.x);
	ALPHA = max(haze, bond.x * smoothstep(0.1, 0.55, thread + bond.y * 0.4)) * fade;
}
