shader_type spatial;
// Small electric arc between two orbital rings of the Arcane Singularity, on a quad stretched from one
// end to the other (UV.x runs along it). A jagged white-lilac line with a violet glow, thin at both
// ends. Each instance's custom data holds x: the seed of its jags, y: how bright it is (0 hides it).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 core_color : source_color = vec4(1.0, 0.95, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.65, 0.25, 1.0, 1.0);
// Width of the line and how far it jags, as parts of the quad's height.
uniform float width = 0.035;
uniform float jag = 0.3;
uniform float brightness = 0.9;
uniform float fade = 1.0;

varying float v_seed;
varying float v_a;

float hash(float p) {
	return fract(sin(p * 127.1 + 311.7) * 43758.5453);
}

float vnoise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

void vertex() {
	v_seed = INSTANCE_CUSTOM.x;
	v_a = INSTANCE_CUSTOM.y;
}

void fragment() {
	float x = UV.x;
	float taper = sin(clamp(x, 0.0, 1.0) * PI);
	float off = (vnoise(x * 9.0 + v_seed) - 0.5) * 2.0 * jag * taper;
	off += (vnoise(x * 27.0 + v_seed * 1.7) - 0.5) * jag * 0.6 * taper;
	float d = abs(UV.y - 0.5 - off * 0.5);
	float line = 1.0 - smoothstep(0.0, width * 0.5, d);
	float glow = exp(-d * d / (width * width * 5.0));
	vec3 col = core_color.rgb * line * 1.4 + glow_color.rgb * glow * 0.8;
	// Capped, so a bad value in one of the factors cannot flood the screen.
	ALBEDO = clamp(col * v_a * taper * brightness * fade, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
