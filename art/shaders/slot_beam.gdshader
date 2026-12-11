shader_type spatial;
// Column of light over a free wall slot while a tower can still be placed there: brightest at the
// floor, fading to nothing at the top, with a slow breathing glow. An open tube with no caps,
// drawn from both sides, so it reads as light and never as a solid post.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

// Palette `slot_beam`.
uniform vec4 beam_color : source_color = vec4(0.922, 0.659, 0.278, 1.0);
// Height of the tube in metres, to turn VERTEX.y into 0 at the floor and 1 at the top.
uniform float height = 4.0;
uniform float strength = 0.55;
// Breaths per second; 0 holds it still (Reduced motion).
uniform float pulse_speed = 0.45;
uniform float pulse_depth = 0.3;

varying float rise;

void vertex() {
	rise = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
}

void fragment() {
	float fade = pow(1.0 - rise, 1.6);
	float breath = 1.0 - pulse_depth * (0.5 + 0.5 * sin(TIME * 6.2831853 * pulse_speed));
	// Edges of the tube seen side on glow more than its face, like a cone of light.
	float rim = 0.55 + 0.45 * (1.0 - abs(dot(NORMAL, VIEW)));
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(fade * breath * rim * strength, 0.0, 1.0);
}
