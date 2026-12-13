shader_type canvas_item;
render_mode unshaded;
// Laid over the picture of the film: a bad signal, and a round window with the rest of the picture
// blurred and darker around it.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float glitch = 0.0;
/// Radius of the window in heights of the screen; everything outside it blurs.
uniform float window = 2.0;
uniform float blur : hint_range(0.0, 1.0) = 0.0;
uniform float shade : hint_range(0.0, 1.0) = 0.0;
/// Darkens the whole picture, for the number over it.
uniform float dim : hint_range(0.0, 1.0) = 0.0;
uniform float film_time = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec3 color;
	if (glitch > 0.0) {
		float tick = floor(film_time * 18.0);
		float wide = floor(uv.y * 9.0);
		float thin = floor(uv.y * 42.0);
		float slip = step(1.0 - 0.35 * glitch, hash(vec2(wide, tick))) * (hash(vec2(tick, wide)) - 0.5) * 0.16 * glitch;
		float fine = hash(vec2(thin, tick + 3.0));
		slip += step(1.0 - 0.4 * glitch, fine) * (fine - 0.8) * 0.10 * glitch + 0.002 * glitch * sin(uv.y * 300.0 + film_time * 40.0);
		float split = 0.010 * glitch * (0.4 + hash(vec2(tick, 9.0)));
		uv.x += slip;
		color = vec3(textureLod(screen, uv + vec2(split, 0.0), 0.0).r, textureLod(screen, uv, 0.0).g, textureLod(screen, uv - vec2(split, 0.0), 0.0).b);
		color += (hash(floor(SCREEN_UV * vec2(480.0, 270.0)) + tick) - 0.5) * 0.09 * glitch;
		color += vec3(0.20, 0.21, 0.23) * glitch * step(0.997 - 0.016 * glitch, hash(vec2(floor(SCREEN_UV.y * 135.0), tick + 7.0))) * step(0.4, hash(vec2(floor(SCREEN_UV.x * 30.0), tick)));
		color *= 1.0 - 0.11 * glitch * step(0.5, fract(SCREEN_UV.y * 200.0));
	} else {
		color = textureLod(screen, uv, 0.0).rgb;
	}
	if (blur > 0.0) {
		float away = length((SCREEN_UV - 0.5) * vec2(size.x / size.y, 1.0));
		float outside = smoothstep(window * 0.95, window * 1.07, away);
		color = mix(color, textureLod(screen, uv, 4.0 * blur).rgb * (1.0 - shade), outside);
	}
	COLOR = vec4(max(color, vec3(0.0)) * (1.0 - dim), 1.0);
}
