shader_type spatial;
// A flat ring on the ground: a bright rim, a faint fill and tongues that crawl round it. Laid on a
// 1 x 1 quad scaled to the reach it stands for. With a half_arc under PI it is a cone from the middle
// toward +Z, its two sides rimmed too; with a strip it is a
// straight band along Z.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.45, 0.1, 0.9);
uniform vec4 fill_color : source_color = vec4(0.9, 0.2, 0.05, 0.16);
uniform float rim_width : hint_range(0.01, 0.5) = 0.1;
uniform float tongues = 14.0;
uniform float speed = 1.4;
// Set per mesh (DemonPool): half the angle of a cone, in radians.
uniform float half_arc : hint_range(0.0, 3.1416) = 3.1416;
// Set per mesh: length over width of a band, 0 for none.
uniform float strip = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float wave = 0.03 * sin(a * tongues + TIME * speed * 3.0) + 0.02 * sin(a * (tongues * 0.5 + 1.0) - TIME * speed * 2.0);
	// How far inside the outline the pixel is.
	float depth = 0.94 + wave - r;
	if (half_arc < 3.14) {
		float off = half_arc - abs(atan(p.x, p.y));
		float ripple = 0.02 * sin(r * tongues * 2.0 - TIME * speed * 3.0);
		depth = min(depth, r * sin(clamp(off, -1.5708, 1.5708)) + ripple * r);
	}
	if (strip > 0.0) {
		float along = p.y * strip;
		depth = min(0.94 - abs(p.x) + 0.05 * sin(along * tongues * 0.4 - TIME * speed * 3.0), (1.0 - abs(p.y)) * strip);
	}
	float inside = smoothstep(0.0, 0.02, depth);
	float rim = (1.0 - smoothstep(0.0, rim_width, depth)) * inside;
	vec4 c = mix(fill_color, rim_color, rim);
	ALBEDO = c.rgb;
	ALPHA = c.a * inside;
}
