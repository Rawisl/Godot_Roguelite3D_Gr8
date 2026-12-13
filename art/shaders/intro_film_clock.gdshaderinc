// The film's clock: a face from a picture and two hands drawn over it.

uniform sampler2D face : filter_linear_mipmap;
uniform vec3 ink : source_color = vec3(0.851, 0.839, 0.796);
uniform float opacity = 1.0;
/// Turns of the hands from XII, clockwise, in radians.
uniform float hour_turn = 0.0;
uniform float minute_turn = 0.0;

float hand(vec2 p, float turn, float reach, float width) {
	p = vec2(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn));
	float blade = p.y < 0.0 ? mix(0.0, width, clamp((p.y + 0.12) / 0.12, 0.0, 1.0))
			: p.y < reach * 0.72 ? mix(width, width * 0.55, p.y / (reach * 0.72))
			: mix(width * 0.55, 0.0, clamp((p.y - reach * 0.72) / (reach * 0.28), 0.0, 1.0));
	float soft = fwidth(p.x) + 0.0005;
	return smoothstep(soft, -soft, abs(p.x) - blade) * step(-0.12, p.y) * step(p.y, reach);
}

float clock(vec2 uv) {
	vec2 p = (uv * 2.0 - 1.0) * vec2(1.0, -1.0) / 0.98;
	float shape = texture(face, uv).a;
	shape = max(shape, hand(p, hour_turn, 0.46, 0.04));
	shape = max(shape, hand(p, minute_turn, 0.8, 0.026));
	float soft = fwidth(p.x) + 0.0005;
	return max(shape, smoothstep(soft, -soft, length(p) - 0.035));
}
