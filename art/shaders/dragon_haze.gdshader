shader_type spatial;
// The air bent by a roar, a bite or the heat before an open mouth (DragonHaze): the picture behind a disc that faces the
// camera, pushed out along a ring that runs outward, or trembling all over it.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear;
// The most the picture moves, as a share of the screen.
uniform float bend = 0.02;
// Set by the script: 0 to 1 over its run, 1 for heat instead of a ring, seconds.
uniform float share = 0.0;
uniform float heat = 0.0;
uniform float clock = 0.0;

void vertex() {
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	POSITION = PROJECTION_MATRIX * vec4(middle.xyz + VERTEX, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 out_way = p / max(r, 0.001);
	float front = mix(0.1, 0.85, 1.0 - (1.0 - share) * (1.0 - share));
	float crooked = 0.05 * sin(atan(p.y, p.x) * 5.0 + 1.3) + 0.03 * sin(atan(p.y, p.x) * 11.0);
	float ring = 1.0 - smoothstep(0.0, 0.16, abs(r - front - crooked));
	vec2 push = out_way * ring * (1.0 - share);
	vec2 tremble = vec2(sin(p.y * 19.0 - clock * 14.0), sin(p.x * 17.0 - clock * 17.0)) * 0.25 * (1.0 - smoothstep(0.4, 0.95, r)) * sin(3.1416 * clamp(share, 0.0, 1.0));
	vec2 move = mix(push, tremble, heat) * bend;
	ALBEDO = texture(screen, SCREEN_UV + move * vec2(1.0, -1.0)).rgb;
	ALPHA = step(0.0004, length(move)) * step(r, 1.0);
}
