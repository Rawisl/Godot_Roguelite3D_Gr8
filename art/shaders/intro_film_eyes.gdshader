shader_type canvas_item;
render_mode unshaded;
// Waking up: a lying oval between two dark lids, and the world behind it blurred.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
/// 0 shut, 1 wide open and past the edges of the screen.
uniform float opening : hint_range(0.0, 1.0) = 0.0;
uniform float blur : hint_range(0.0, 1.0) = 1.0;
uniform float light = 1.0;

void fragment() {
	// Four taps between the coarse steps of the blurred picture, so no blocks show.
	float level = blur * 5.5;
	vec2 step_size = SCREEN_PIXEL_SIZE * exp2(level) * 0.5;
	vec3 world = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		world += textureLod(screen, SCREEN_UV + step_size * vec2(i < 2 ? -1.0 : 1.0, i % 2 == 0 ? -1.0 : 1.0), level).rgb * 0.25;
	}
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - 0.5) * vec2(size.x / size.y, 1.0);
	float wide = smoothstep(0.55, 1.0, opening);
	// The lids reach the corners of any screen, however wide.
	vec2 oval = vec2(size.x / size.y * mix(0.47, 1.15, wide), 0.57 * opening + 0.95 * wide);
	float edge = length(p / max(oval, vec2(0.001)));
	float lids = smoothstep(1.0 - min(0.10 / max(oval.y, 0.05), 0.6), 1.04, edge);
	COLOR = vec4(world * light * (1.0 - lids) * step(0.001, opening), 1.0);
}
