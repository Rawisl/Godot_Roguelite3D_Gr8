shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The soul: a small flame that always faces the camera, with a soft halo.

uniform vec3 core : source_color = vec3(1.0, 0.97, 0.85);
uniform vec3 edge : source_color = vec3(1.0, 0.60, 0.25);
uniform vec3 halo_color : source_color = vec3(1.0, 0.68, 0.35);
uniform float strength = 1.0;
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

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 v = vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0;
	float halo = exp(-dot(v, v) * 7.0) * 0.55;
	vec2 p = v * 3.4;
	p.y += 0.35;
	p.x += (noise(vec2(p.y * 2.0 - film_time * 4.0, film_time)) - 0.5) * 0.5 * smoothstep(-0.2, 1.2, p.y);
	float width = 0.42 * (1.0 - smoothstep(-0.1, 1.25, p.y));
	float body = p.y < -0.1 ? 1.0 - smoothstep(0.15, 0.45, length(p - vec2(0.0, -0.1)))
			: (1.0 - smoothstep(width * 0.25, max(width, 0.001), abs(p.x)))
			* (1.0 - smoothstep(0.95, 1.2, p.y));
	ALBEDO = (mix(edge, core, smoothstep(0.3, 1.0, body)) * body * 1.4 + halo_color * halo) * strength;
}
