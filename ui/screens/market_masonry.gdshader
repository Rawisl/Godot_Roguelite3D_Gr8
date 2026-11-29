shader_type canvas_item;

// Blend the tavern masonry into the two rendered ground-floor facades.
uniform sampler2D masonry : source_color, repeat_enable, filter_linear_mipmap;

uniform float shop_focus : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 street = texture(TEXTURE, UV);
	if (shop_focus > 0.0) {
		vec3 blurred = textureLod(TEXTURE, UV, 3.6 * shop_focus).rgb;
		street.rgb = mix(street.rgb, blurred * 0.88, shop_focus);
	}
	float sides = max(1.0 - smoothstep(0.18, 0.23, UV.x), smoothstep(0.80, 0.86, UV.x));
	float facade = smoothstep(0.33, 0.39, UV.y) * (1.0 - smoothstep(0.66, 0.73, UV.y));
	float stone_tone = smoothstep(0.22, 0.46, street.g) * (1.0 - smoothstep(0.17, 0.35, street.r - street.b));
	vec3 grain = texture(masonry, UV * vec2(5.0, 2.8)).rgb;
	COLOR = vec4(street.rgb * mix(vec3(1.), vec3(0.82) + mix(grain, vec3(0.45), shop_focus) * 0.55, sides * facade * stone_tone), street.a);
}
