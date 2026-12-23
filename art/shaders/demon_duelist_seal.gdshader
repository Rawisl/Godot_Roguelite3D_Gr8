shader_type spatial;
// The seal of the backstep on the ground: a thin outer ring and a sign of three blades in the middle. It draws itself
// while it arms, stands steady and dim, and lights up once it is stepped on. Laid on a 1 x 1 plane scaled to its reach.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 rim_color : source_color = vec4(0.75, 0.2, 1.0, 0.8);
uniform vec4 fill_color : source_color = vec4(0.3, 0.03, 0.5, 0.22);
// What the sign turns to as its fuse burns.
uniform vec4 lit_color : source_color = vec4(0.96, 0.86, 1.0, 1.0);
uniform float ring_width : hint_range(0.01, 0.2) = 0.05;
// Set by the script: 0 to 1 while it draws itself, and while its fuse burns; radians the sign has turned.
uniform float drawn = 1.0;
uniform float lit = 0.0;
uniform float turn = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float around = fract(a / 6.2831853 + 0.5);
	float ring = 1.0 - smoothstep(ring_width * 0.6, ring_width, abs(r - 0.93));
	ring = max(ring, 0.7 * (1.0 - smoothstep(ring_width * 0.3, ring_width * 0.6, abs(r - 0.46))));
	ring *= step(around, drawn);
	// Three blades, points outward.
	float third = 6.2831853 / 3.0;
	float leaf = mod(a + turn, third) - third * 0.5;
	float along = r * cos(leaf);
	float aside = abs(r * sin(leaf));
	float blade = (1.0 - smoothstep(0.7, 1.0, aside / max(0.11 * (1.0 - along / 0.72), 0.001))) * step(0.08, along) * step(along, 0.72);
	blade *= smoothstep(0.0, 1.0, drawn);
	float mark = max(ring, blade);
	vec4 c = mix(fill_color, rim_color, mark);
	c.rgb = mix(c.rgb, lit_color.rgb, mark * lit);
	c.a = mix(c.a, 1.0, mark * lit);
	ALBEDO = c.rgb;
	ALPHA = c.a * (1.0 - smoothstep(0.97, 1.0, r)) * mix(0.4, 1.0, drawn);
}
