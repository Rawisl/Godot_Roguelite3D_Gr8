shader_type canvas_item;

// Full-screen glitch for the hidden boss's arrival: rows of the screen slide sideways in bands,
// the colour channels split, and a red tint with static flickers over it. intensity 0 shows the
// screen untouched; the overlay drives it from 1 down to 0.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint : source_color = vec4(0.85, 0.08, 0.1, 1.0);
uniform float band_count = 28.0;
uniform float max_shift = 0.06;
uniform float channel_split = 0.012;
uniform float static_amount = 0.25;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float t = floor(TIME * 18.0);
	float band = floor(SCREEN_UV.y * band_count);
	float shift = (hash(vec2(band, t)) - 0.5) * 2.0 * max_shift * intensity * step(0.55, hash(vec2(t, band * 0.37)));
	vec2 uv = SCREEN_UV + vec2(shift, 0.0);
	float split = channel_split * intensity;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(split, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(split, 0.0)).b;
	float noise = hash(SCREEN_UV * 400.0 + t);
	col = mix(col, vec3(noise), static_amount * intensity * step(0.7, hash(vec2(band, t + 3.0))));
	col = mix(col, col * tint.rgb * 1.6, 0.45 * intensity);
	COLOR = vec4(col, 1.0);
}
