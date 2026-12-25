shader_type canvas_item;
// The lettering with a thick ink outline, so its red word reads on the red picture. The quad is grown
// for the outline, which would otherwise be cut at the edge of the texture.
uniform float width = 13.0;
uniform vec4 ink : source_color = vec4(0.05, 0.012, 0.03, 1.0);
varying vec4 tint;

void vertex() {
	vec2 side = UV * 2.0 - 1.0;
	VERTEX += side * width;
	UV += side * width * TEXTURE_PIXEL_SIZE;
	tint = COLOR;
}

vec4 letter(sampler2D tex, vec2 uv) {
	vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	return texture(tex, uv) * inside.x * inside.y;
}

void fragment() {
	vec4 here = letter(TEXTURE, UV);
	float near = 0.0;
	for (int i = 0; i < 16; i++) {
		float a = float(i) * TAU / 16.0;
		near = max(near, letter(TEXTURE, UV + vec2(cos(a), sin(a)) * width * 0.9 * TEXTURE_PIXEL_SIZE).a);
	}
	COLOR = vec4(mix(ink.rgb, texture(TEXTURE, UV).rgb, here.a), max(here.a, near)) * tint;
}
