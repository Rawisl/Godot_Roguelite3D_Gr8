// Fills a round crest with a square icon: trims the icon's own square frame and cuts the rest
// to a circle with a soft edge.
shader_type canvas_item;

// Share of each side taken off, the width of the gold frame baked into the icon art.
uniform float trim : hint_range(0.0, 0.3) = 0.12;

void fragment() {
	vec4 color = texture(TEXTURE, mix(vec2(trim), vec2(1.0 - trim), UV));
	float edge = 1.0 - smoothstep(0.47, 0.5, length(UV - vec2(0.5)));
	COLOR = vec4(color.rgb, color.a * edge) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
