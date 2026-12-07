shader_type canvas_item;
uniform float burst = 0.0;
float noise(float x) {
	return fract(sin(x * 73.17) * 4375.32);
}
void fragment() {
	if (burst > 0.0) {
		float tick = floor(TIME * 32.0);
		float band = noise(floor(UV.y * 53.0) + tick);
		float fine = noise(floor(UV.y * 420.0) + tick);
		float shift = (band - 0.5) * step(0.67, band) * 0.15 + (fine - 0.5) * 0.012;
		vec2 uv = UV + vec2(shift * burst, 0.0);
		vec2 split = vec2(0.008 * burst, 0.0);
		vec4 a = texture(TEXTURE, uv - split);
		vec4 b = texture(TEXTURE, uv);
		vec4 c = texture(TEXTURE, uv + split);
		vec3 rgb = vec3(a.r * a.a, b.g * b.a, c.b * c.a);
		COLOR = vec4(rgb * (1.0 - 0.32 * burst * step(0.7, fine)), max(a.a, max(b.a, c.a)));
	}
}
