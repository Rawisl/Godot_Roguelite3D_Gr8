// What the soft effects of the abyss are made of (materials abyss_soft_*): nothing solid, only fire, smoke and light torn by
// one noise texture (tools/vfx/make_abyss_grain.py). They are blended premultiplied: ALBEDO is what light they add, ALPHA how
// much of the picture behind they cover, so one shader holds both glowing fire and black smoke.

uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;

// Smooth rolling smoke, thin wisps, round puffs: each 0 to 1, spread evenly.
float billow(vec2 p) {
	return texture(grain, p).r;
}

float wisp(vec2 p) {
	return texture(grain, p).g;
}

float puff(vec2 p) {
	return texture(grain, p).b;
}

float chance_of(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

// The colour of a fire from its rim, 0, to its heart, 1: smoke, embers, flame, white. A thin fire never gets to white.
vec3 burning(float heat, vec3 ink, vec3 glow, vec3 core) {
	vec3 color = mix(ink, glow * 0.38, smoothstep(0.03, 0.34, heat));
	color = mix(color, glow * 0.9, smoothstep(0.3, 0.58, heat));
	color = mix(color, min(glow * 1.3 + core * 0.1, vec3(1.0)), smoothstep(0.58, 0.82, heat));
	return mix(color, core, smoothstep(0.84, 1.05, heat));
}
