shader_type spatial;
// The shock wave the lightning sword's dragon sends out (thunder_shock_look.gd): one ring whose front is `front`
// metres from the node. UV.x is the share of the way round. UV2.x 0 is the band on the ground, UV.y from its back to
// its front: a thick crooked line of lightning at the front, thinner closed loops and violet light behind it. UV2.x 1
// is the fence that stands on the front, UV.y up it: crooked lines that jump, brightest at the ground.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/thunder_sword.gdshaderinc"

uniform float front = 1.0;
// 0 while it runs, 1 when it is gone.
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float band = 2.7;
uniform float fence = 1.7;
uniform float seed = 0.0;
// Metres: half the thickness of the front's line, and the ground's band above the ground.
uniform float line_width = 0.17;
uniform float lift = 0.07;

varying vec2 p;
varying float behind;
varying float high;
varying flat float upright;

void vertex() {
	upright = UV2.x;
	float turn = UV.x * 6.2831853;
	vec2 way = vec2(cos(turn), sin(turn));
	behind = (1.0 - UV.y) * min(band, front) * (1.0 - upright);
	high = UV.y * fence * upright;
	// The line at the front strays outward too, so the band ends a little past it.
	p = way * (front + 0.35 * (1.0 - upright) - behind);
	VERTEX = vec3(p.x, lift + high, p.y);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float jump = floor(clock * jumps);
	float whole = 1.0 - gone;
	vec4 acc;
	if (upright < 0.5) {
		// Two bends of the line, broad ones and small jags; both are read from the place on the ground, so it closes.
		float broad = texture(noise_tex, p * 0.13 + vec2(seed, jump * 0.131)).r - 0.5;
		float jag = texture(noise_tex, p * 0.55 + vec2(jump * 0.273, seed)).b - 0.5;
		float d = behind - 0.75 - broad * 1.1 - jag * 0.45;
		acc = bolt(abs(d), line_width * mix(1.0, 0.25, gone), 0.4);
		float level = texture(noise_tex, p * 0.16 + seed).r + jag * 0.12;
		float loops = abs(fract(level * 3.0 - gone * 0.4) - 0.5);
		float trail = smoothstep(0.35, 0.9, behind) * (1.0 - smoothstep(band * 0.45, band, behind));
		acc = over(acc, bolt(loops * 2.2, 0.085 * whole, 0.1) * trail);
		float light = pow(1.0 - clamp(behind / band, 0.0, 1.0), 2.0) * smoothstep(0.0, 0.5, behind) * 0.5;
		acc = over(acc, vec4(rim_color.rgb * light, light * 0.5));
	} else {
		// Whole numbers of turns of the noise round the ring, so it closes.
		acc = vec4(0.0);
		for (int i = 0; i < 2; i++) {
			float n = float(i);
			float broad = texture(noise_tex, vec2(UV.x * 9.0, seed + n * 0.37 + jump * 0.131)).r;
			float jag = texture(noise_tex, vec2(UV.x * 34.0, seed + n * 0.61 + jump * 0.273)).b - 0.5;
			float at = fence * (0.06 + broad * 0.62) + jag * 0.42;
			float torn = smoothstep(0.32, 0.5, texture(noise_tex, vec2(UV.x * 13.0, n * 0.5 + jump * 0.057)).b);
			acc = over(acc, bolt(abs(high - max(at, 0.05)), 0.06 * whole * torn, 0.13) * torn);
		}
		float glow = pow(1.0 - clamp(high / fence, 0.0, 1.0), 2.5) * 0.45;
		acc = over(acc, vec4(rim_color.rgb * glow, glow * 0.4));
	}
	acc *= whole;
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
