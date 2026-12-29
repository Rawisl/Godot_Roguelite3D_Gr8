shader_type spatial;
// A red circle hung across the beam's way: a hard rim, a thin one inside it and marks running round between them.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float seen = 0.0;
uniform float flare = 0.0;
uniform float turn = 1.0;
varying vec2 spot;
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float r = length(spot);
	float angle = atan(spot.y, spot.x) / 6.2831853 + TIME * 0.22 * turn;
	float rim = exp(-abs(r - 0.93) * 55.0) + 0.45 * exp(-abs(r - 0.93) * 11.0);
	float inner = exp(-abs(r - 0.7) * 80.0) * step(0.18, fract(angle * 3.0));
	float marks = smoothstep(0.42, 0.5, abs(fract(angle * 24.0) - 0.5)) * smoothstep(0.73, 0.76, r) * smoothstep(0.88, 0.85, r);
	float lit = (rim + inner * 0.9 + marks * 0.7) * step(r, 1.0);
	ALBEDO = mix(vec3(0.8, 0.012, 0.02), vec3(1.0, 0.3, 0.22), clamp(rim * 0.4 + flare * 0.4, 0.0, 1.0));
	ALPHA = clamp(lit, 0.0, 1.0) * seen;
}
