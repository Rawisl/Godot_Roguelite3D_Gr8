shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// The floor of the champion's ring: a molten line that cannot be crossed, burnt ground inside it and a
// turning band of marks. The line drains from bright to dull as the ring runs out of time.
uniform float fade = 1.0;
uniform float left = 1.0;
uniform float open = 1.0;
// Where the line lies, in the plane's own half width.
uniform float edge = 0.9;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p) / max(open, 0.02);
	float a = fract(atan(p.x, -p.y) / TAU);
	float wobble = sin(a * TAU * 23.0 + TIME * 3.0) * 0.006 + sin(a * TAU * 41.0 - TIME * 5.0) * 0.004;
	float line = 1.0 - smoothstep(0.028, 0.038, abs(r - edge - wobble));
	float heart = 1.0 - smoothstep(0.006, 0.014, abs(r - edge - wobble));
	float rim = 1.0 - smoothstep(0.016, 0.022, abs(r - edge - 0.055));
	float band = 1.0 - smoothstep(0.02, 0.026, abs(r - edge + 0.12));
	float dash = step(0.42, fract(a * 36.0 + TIME * 0.25));
	float burnt = step(r, edge) * (0.14 + 0.3 * smoothstep(0.45, edge, r));
	float spent = step(left, a);

	vec3 c = vec3(0.3, 0.02, 0.01);
	float alpha = burnt;
	c = mix(c, vec3(1.0, 0.42, 0.04), band * dash);
	alpha = max(alpha, band * dash * 0.85);
	c = mix(c, vec3(0.06, 0.015, 0.01), rim);
	alpha = max(alpha, rim * 0.85);
	vec3 molten = mix(vec3(1.0, 0.5, 0.03), vec3(1.0, 0.93, 0.55), heart);
	molten = mix(molten, vec3(0.62, 0.07, 0.02), spent);
	c = mix(c, molten, line);
	alpha = max(alpha, line);
	ALBEDO = c;
	ALPHA = fade * alpha;
}
