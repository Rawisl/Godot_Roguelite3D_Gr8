shader_type canvas_item;
// Full-screen pass of the Hazard exit cinematic: digital glitch (slices shifted sideways, colour
// channels split, scanlines), the drain to black and white, and the colour inversion at the end.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
// 0 none, 1 full glitch. The cinematic pulses it in short bursts.
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
// 1 full colour, 0 black and white.
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
// Extra contrast while grey, so the island reads as a stark print.
uniform float contrast : hint_range(0.5, 2.0) = 1.0;
// 0 picture, 1 colours inverted.
uniform float invert : hint_range(0.0, 1.0) = 0.0;
// Changes on every burst so each glitch looks different.
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (glitch > 0.0) {
		// Horizontal slices of random height jump sideways.
		float band = floor(uv.y * mix(8.0, 40.0, hash(vec2(seed, 1.0))));
		float jump = hash(vec2(band, floor(TIME * 24.0)));
		if (jump < glitch * 0.55) {
			uv.x += (hash(vec2(band, 3.0)) - 0.5) * 0.18 * glitch;
		}
		// Blocks that freeze on another part of the frame.
		vec2 block = floor(uv * vec2(14.0, 9.0));
		if (hash(block + floor(TIME * 18.0)) < glitch * 0.08) {
			uv += (vec2(hash(block), hash(block + 7.0)) - 0.5) * 0.12;
		}
	}
	float split = 0.012 * glitch;
	vec3 col;
	col.r = texture(screen, uv + vec2(split, 0.0)).r;
	col.g = texture(screen, uv).g;
	col.b = texture(screen, uv - vec2(split, 0.0)).b;
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	grey = clamp((grey - 0.5) * contrast + 0.5, 0.0, 1.0);
	col = mix(vec3(grey), col, saturation);
	// Scanlines and a little noise while glitching.
	float scan = 0.85 + 0.15 * sin(SCREEN_UV.y * 900.0);
	col *= mix(1.0, scan, glitch);
	col += (hash(SCREEN_UV * 400.0 + TIME) - 0.5) * 0.12 * glitch;
	col = mix(col, vec3(1.0) - col, invert);
	COLOR = vec4(col, 1.0);
}
