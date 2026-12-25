shader_type spatial;
// Every model of the dark point map: its colour is in the corners of the mesh, so all of them share this one material.
// The export raises the corner colours to 1 / 2.2, which is how this renderer wants them: it lights in the colours of
// the screen. Alpha 1 is stone, with the rough
// texture of the ground on it; below a half it is plain colour that shines with 8 times its alpha.

// The rough face of the rock; middle grey changes nothing.
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
// Over all stone, to sit with the ground of the game.
uniform vec4 tint : source_color = vec4(1.0);
uniform float brightness : hint_range(0.0, 3.0) = 1.0;
// How strongly the crystal, the lamps and the carved lines shine.
uniform float shine : hint_range(0.0, 3.0) = 1.0;

// The texture was made to be multiplied in linear light.
const float GAMMA = 1.0 / 2.2;

void fragment() {
	if (COLOR.a > 0.7) {
		ALBEDO = COLOR.rgb * pow(texture(grain, UV).r * 2.0, GAMMA) * tint.rgb * brightness;
	} else {
		ALBEDO = COLOR.rgb;
		EMISSION = COLOR.rgb * COLOR.a * 8.0 * shine;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
