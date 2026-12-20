shader_type spatial;
// The poison a cloud leaves: cel blobs sliding over each other with bubbles popping, on world
// UVs. It writes depth, so the many discs of one trail never darken where they overlap.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_always;

uniform vec4 color_deep : source_color = vec4(0.27, 0.09, 0.5, 1.0);
uniform vec4 color_mid : source_color = vec4(0.5, 0.22, 0.82, 1.0);
uniform vec4 color_froth : source_color = vec4(0.86, 0.7, 1.0, 1.0);
uniform float alpha_max : hint_range(0.0, 1.0) = 0.82;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	// UV is the world's x and z over 4.
	vec2 p = UV * 4.0;
	float n = noise(p * 1.1 + vec2(TIME * 0.35, -TIME * 0.2)) * 0.6
			+ noise(p * 2.3 - vec2(TIME * 0.25, TIME * 0.3)) * 0.4;
	vec3 color = mix(color_deep.rgb, color_mid.rgb, step(0.47, n));
	color = mix(color, color_froth.rgb, step(0.73, n));
	// One bubble a cell, each on its own beat: it grows as a ring, then is gone.
	vec2 cell = floor(p * 1.3);
	vec2 spot = vec2(hash(cell), hash(cell + 19.0)) * 0.5 + 0.25;
	float life = fract(TIME * (0.5 + hash(cell + 7.0) * 0.6) + hash(cell + 3.0));
	float size = 0.06 + life * 0.2;
	float d = length(fract(p * 1.3) - spot);
	float ring = step(size - 0.045, d) * step(d, size) * step(life, 0.85);
	color = mix(color, color_froth.rgb, ring);
	ALBEDO = color;
	ALPHA = clamp(mix(alpha_max, 1.0, ring) * fade, 0.0, 1.0);
}
