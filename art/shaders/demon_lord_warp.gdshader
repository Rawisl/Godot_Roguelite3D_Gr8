shader_type canvas_item;
// The blow of the abyss eye on whoever met its look (LordEye): the picture is drawn in round the eye for an instant and
// lets go again, its rim gone dark and red.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 tint_color : source_color = vec4(0.66, 0.06, 0.3, 1.0);
uniform float strength : hint_range(0.0, 0.2) = 0.07;
// Set by the script: where the eye is on the screen, 1 to 0.
uniform vec2 middle = vec2(0.5, 0.4);
uniform float power = 0.0;

void fragment() {
	vec2 away = SCREEN_UV - middle;
	float far = length(away * vec2(1.6, 1.0));
	float wave = sin(far * 22.0 - power * 9.0) * exp(-far * 2.2);
	vec2 from = SCREEN_UV - away * (strength * power * (1.0 - smoothstep(0.0, 1.1, far)) + wave * 0.02 * power);
	vec3 color = textureLod(screen, clamp(from, vec2(0.001), vec2(0.999)), 0.0).rgb;
	color = mix(color, tint_color.rgb * 0.5, smoothstep(0.35, 1.0, far) * power * 0.55);
	COLOR = vec4(color, 1.0);
}
