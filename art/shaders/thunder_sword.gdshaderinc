// Shared by the lightning sword's effects (thunder_sword_*.gdshader): the noise their lines are bent and broken
// with and their colours, a thin white core in a blue-violet rim. noise_tex tiles; its channels are three
// different noises spread evenly over 0..1: R soft clouds, G thin veins, B small lumps.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 core_color : source_color = vec4(0.965, 0.965, 1.0, 1.0);
uniform vec4 bolt_color : source_color = vec4(0.541, 0.518, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.333, 0.18, 0.957, 1.0);
uniform vec4 deep_color : source_color = vec4(0.133, 0.055, 0.396, 1.0);
uniform float brightness = 1.05;
uniform float core_gain = 1.8;
// Shapes a line takes in a second: lightning jumps from one to the next instead of flowing.
uniform float jumps = 22.0;
// Seconds of game time: the script counts them, so it holds on Pause and follows the game speed.
uniform float clock = 0.0;

// How far a line strays from its middle at a place along it, -1..1: broad bends with small sharp jags on them.
float stray(float along, float line, float jump) {
	float broad = texture(noise_tex, vec2(along * 0.23, line * 0.317 + jump * 0.131)).r - 0.5;
	float jag = texture(noise_tex, vec2(along * 0.9, line * 0.731 + jump * 0.273)).b - 0.5;
	return broad * 1.35 + jag * 0.65;
}

// One line of lightning seen `d` metres beside its middle, `wide` metres thick: rgb already times its alpha.
vec4 bolt(float d, float wide, float glow) {
	float core = 1.0 - smoothstep(wide * 0.45, wide, d);
	float near = exp(-max(d - wide * 0.4, 0.0) / max(wide * 1.5, 0.001));
	float far = exp(-d / max(glow, 0.001));
	float a = clamp(near * 0.85 + far * 0.4, 0.0, 1.0) * step(0.0005, wide);
	vec3 rgb = mix(rim_color.rgb, bolt_color.rgb, near) * a;
	return vec4(mix(rgb, core_color.rgb * core_gain, core), max(a * 0.6, core));
}

vec4 over(vec4 top, vec4 below) {
	return top + below * (1.0 - clamp(top.a, 0.0, 1.0));
}
