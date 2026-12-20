shader_type spatial;
// The moon of Moon Stride, one flat quad whose width is the moon's diameter: the disc fills the quad, so its edge
// sits exactly on the width that hits. While the moon waxes behind the commander `fill` (0 to 1) is the lit part,
// drawn as the disc minus a copy of itself pushed to the left, so it grows from a thin crescent on the right to
// the whole disc; the rest of the disc is a dim night-blue body. In flight `fill` is 1 and `flight` 1 turns the
// body dim and the rim bright, brightest along the top, so the disc reads as a crescent-edged blade. `flare`
// lights the rim once when the moon is full. fox_hole (the commander's place in the quad, -1 to 1 on each axis)
// and fox_radius thin the moon out where it covers the commander, by fox_dim. `fade` hides it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 lit_color : source_color = vec4(0.72, 0.84, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.1, 0.16, 0.42, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform float fill : hint_range(0.0, 1.0) = 0.1;
uniform float flight : hint_range(0.0, 1.0) = 0.0;
uniform float flare : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
// Width of the bright rim, as a share of the radius, and the share of the body that shows in the night part.
uniform float rim_width : hint_range(0.0, 0.5) = 0.12;
uniform float body_light : hint_range(0.0, 1.0) = 0.2;
// Share of the body brightness that stays in flight (the rim carries the shape).
uniform float flight_body : hint_range(0.0, 1.0) = 0.55;
uniform vec2 fox_hole = vec2(0.0, 0.0);
uniform float fox_radius : hint_range(0.01, 2.0) = 0.5;
uniform float fox_dim : hint_range(0.0, 1.0) = 0.7;
uniform float game_time = 0.0;
// 1 lets the lit part shimmer, 0 keeps it still and lowers the core (Reduce flashing).
uniform float flicker = 1.0;
// Share of the core that stays when flicker is 0.
uniform float calm_core : hint_range(0.0, 1.0) = 0.7;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	float soft = 0.02;
	float disc = 1.0 - smoothstep(1.0 - soft, 1.0, r);
	// The lit part: inside the disc and outside the copy pushed left.
	float shift = 2.0 * fill;
	float shade = smoothstep(1.0 - soft, 1.0, length(p - vec2(-shift, 0.0)));
	float lit = disc * (fill >= 0.999 ? 1.0 : shade);
	float shimmer = 1.0 + 0.08 * sin(game_time * 5.0 + p.x * 3.0) * flicker;
	float core = pow(clamp(1.0 - r, 0.0, 1.0), 2.0) * mix(calm_core, 1.0, flicker);
	vec3 body = deep_color.rgb * body_light * disc * mix(1.0, flight_body, flight);
	vec3 face = mix(lit_color.rgb, core_color.rgb, core) * lit * shimmer * mix(1.0, flight_body, flight);
	// The rim: a thin band along the edge, brightest along the top in flight.
	float rim = smoothstep(1.0 - rim_width, 1.0 - soft, r) * disc;
	float top = mix(1.0, 0.35 + 0.65 * clamp(p.y * 0.5 + 0.5, 0.0, 1.0), flight);
	vec3 edge = mix(lit_color.rgb, core_color.rgb, 0.5) * rim * top * (mix(0.45, 1.0, flight) + flare * 1.6);
	// Thinner where the moon covers the commander.
	float hole = 1.0 - fox_dim * (1.0 - smoothstep(fox_radius * 0.5, fox_radius, length(p - fox_hole)));
	ALBEDO = (body + face + edge) * hole * fade;
	ALPHA = 1.0;
}
