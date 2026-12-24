shader_type canvas_item;
// The commander cannot see: the picture smears into dim shapes, a little clearer in the middle.
uniform sampler2D screen : hint_screen_texture, filter_linear;
// 0 sees everything, 1 is blind.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// Pixels the smear reaches at full strength.
uniform float reach = 26.0;
uniform vec4 tint : source_color = vec4(0.04, 0.01, 0.08, 1.0);
uniform float dim : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * reach * amount;
	vec3 sum = texture(screen, SCREEN_UV).rgb;
	for (int i = 0; i < 8; i++) {
		vec2 way = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854));
		sum += texture(screen, SCREEN_UV + way * px).rgb + texture(screen, SCREEN_UV + way.yx * px * 0.5).rgb;
	}
	vec3 smear = sum / 17.0;
	float edge = mix(0.75, 1.0, smoothstep(0.1, 0.55, distance(SCREEN_UV, vec2(0.5))));
	COLOR = vec4(mix(smear, tint.rgb, dim * amount * edge), step(0.001, amount));
}
