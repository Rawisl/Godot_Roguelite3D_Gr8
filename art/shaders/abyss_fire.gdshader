shader_type spatial;
// Fire in the round (AbyssFire, AbyssBladeFire, the curtain of a duel): a sleeve whose skin is pushed out and torn by
// rolling noise. White-hot low down, red above, black at the tips.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Tongues round it, how far they stand out as a share of its radius, and how fast they roll up.
uniform float tongues = 5.0;
uniform float swell = 0.45;
uniform float roll_speed = 2.6;
// Its width at the foot and at the top, as shares.
uniform float foot = 1.0;
uniform float top = 0.55;
// Its width while it has no power yet, against its full one.
uniform float closed : hint_range(0.0, 1.0) = 0.6;
// How torn it is, and how much less so at its foot.
uniform float torn : hint_range(0.0, 1.0) = 0.62;
uniform float reach : hint_range(0.0, 1.0) = 0.5;
uniform float solid : hint_range(0.0, 1.0) = 0.85;
// Where white turns to red and red to black, up the flame.
uniform float white_to : hint_range(0.0, 1.0) = 0.22;
uniform float black_from : hint_range(0.0, 1.0) = 0.72;
// Set by the script: seconds, how strong it burns, and how much of it is gone from the ground up.
uniform float clock = 0.0;
uniform float power = 1.0;
uniform float gone = 0.0;

varying float out_by;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Closed round the sleeve: x repeats every `turns`.
float noise(vec2 p, float turns) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mod(i.x, turns);
	float b = mod(i.x + 1.0, turns);
	return mix(mix(hash(vec2(a, i.y)), hash(vec2(b, i.y)), f.x), mix(hash(vec2(a, i.y + 1.0)), hash(vec2(b, i.y + 1.0)), f.x), f.y);
}

void vertex() {
	out_by = noise(vec2(UV.x * tongues, UV.y * 2.5 - clock * roll_speed), tongues);
	float wide = mix(foot, top, UV.y) * (1.0 + (out_by - 0.35) * swell * smoothstep(0.0, 0.3, UV.y));
	VERTEX.xz *= wide * mix(closed, 1.0, power);
	VERTEX.y *= mix(0.4, 1.0, power) * (0.8 + 0.4 * out_by);
}

void fragment() {
	float lick = noise(vec2(UV.x * tongues * 2.0, UV.y * 2.6 - clock * roll_speed * 1.5), tongues * 2.0) * 0.62
			+ noise(vec2(UV.x * tongues * 5.0, UV.y * 5.5 - clock * roll_speed * 2.4), tongues * 5.0) * 0.38;
	float dense = lick + (1.0 - UV.y) * reach - torn;
	if (dense < 0.0 || power <= 0.0 || UV.y < gone - lick * 0.25) {
		discard;
	}
	float height = UV.y + (0.5 - lick) * 0.7;
	// Dark seams between the tongues.
	height = mix(height, 1.0, (1.0 - smoothstep(0.0, 0.1, dense)) * 0.6);
	vec3 color = mix(core_color.rgb, min(glow_color.rgb * 1.8 + vec3(0.1, 0.02, 0.0), vec3(1.0)), smoothstep(white_to * 0.4, white_to, height));
	color = mix(color, glow_color.rgb, smoothstep(white_to, (white_to + black_from) * 0.5, height));
	color = mix(color, ink_color.rgb, smoothstep(black_from, 1.0, height));
	ALBEDO = color;
	// Its open foot melts into the ground instead of ending in an edge.
	ALPHA = solid * smoothstep(0.0, 0.08, dense) * smoothstep(0.0, 0.1, UV.y) * power;
}
