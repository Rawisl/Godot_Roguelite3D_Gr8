shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The way out: an upright oval of turning light that opens from its middle. UV covers more than
// the oval, so its halo has room.

uniform vec3 deep : source_color = vec3(0.68, 0.43, 0.19);
uniform vec3 warm : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 heart : source_color = vec3(1.0, 0.98, 0.93);
uniform vec3 rim_color : source_color = vec3(1.0, 0.87, 0.60);
uniform vec3 halo_color : source_color = vec3(1.0, 0.70, 0.38);
/// Size of the quad next to the oval.
uniform vec2 margin = vec2(1.4375, 1.2593);
uniform float open = 0.0;
uniform float film_time = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * margin;
	float tick = floor(film_time * 11.0);
	float band = step(0.93, hash(vec2(floor(p.y * 16.0) + 40.0, tick)));
	p.x += band * 0.14 * (hash(vec2(tick, floor(p.y * 16.0) + 40.0)) - 0.5);
	float from_middle = length(p);
	vec2 way = p / max(from_middle, 0.001);
	float edge = 0.93 * open * (1.0 + 0.07 * (noise(way * 3.0 + film_time * 1.5) - 0.5));
	float off = from_middle - edge;
	float turn = atan(p.y, p.x) * 2.0 + from_middle * 7.0 - film_time * 2.2;
	float swirl = noise(vec2(cos(turn) * 2.0 + from_middle * 5.0 - film_time * 1.6, sin(turn) * 2.0 + from_middle * 3.0) + 20.0);
	float middle = exp(-from_middle * from_middle / (open * open * 0.22 + 0.001));
	vec3 inner = mix(deep, warm, smoothstep(0.25, 0.8, swirl)) * 0.75;
	inner = mix(inner, heart, clamp(middle * 1.15, 0.0, 1.0));
	inner += warm * smoothstep(0.86, 1.0, sin(from_middle / max(open, 0.01) * 16.0 - film_time * 6.0)) * 0.2 * (1.0 - middle);
	float inside = smoothstep(0.012, -0.012, off);
	float rim = exp(-off * off * 700.0);
	float halo = exp(-max(off, 0.0) * 9.0) * 0.5 * (1.0 - inside);
	float cover = clamp(inside + rim + halo, 0.0, 1.0);
	ALBEDO = (inner * inside + rim_color * rim * 1.3 + halo_color * halo) / max(cover, 0.001);
	ALPHA = cover * smoothstep(0.0, 0.04, open) * (1.0 - band * 0.25) * smoothstep(1.0, 0.9, max(abs(UV.x * 2.0 - 1.0), abs(UV.y * 2.0 - 1.0)));
}
