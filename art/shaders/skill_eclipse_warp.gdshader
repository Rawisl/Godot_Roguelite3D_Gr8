shader_type spatial;
// The space bent round Eclipse's heart: a flat disc that redraws the opaque ground behind it, twisted and drawn
// toward the middle, more the nearer it. It is drawn before the other see-through things, so they lie on top.
// `strength` (0 to 1) brings it in and out.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// The most the picture moves, as a share of the screen.
uniform float bend = 0.035;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float amount = pow(clamp(1.0 - r, 0.0, 1.0), 1.5) * strength;
	vec2 pull = vec2(p.x, p.y) / max(r, 0.001) * amount;
	vec2 twist = vec2(-pull.y, pull.x);
	ALBEDO = texture(screen, SCREEN_UV + (pull * 0.7 + twist) * bend).rgb;
	ALPHA = step(0.001, amount);
}
