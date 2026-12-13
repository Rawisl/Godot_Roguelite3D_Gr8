shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
// The soul once it has its own shape again: the fox as a body of fire with a bright outline.
// Drawn in the transparent pass, so the hanging clock stays behind it.

uniform vec3 ember : source_color = vec3(1.0, 0.58, 0.25);
uniform vec3 outline : source_color = vec3(1.0, 0.81, 0.51);
uniform float presence : hint_range(0.0, 1.0) = 1.0;
uniform float film_time = 0.0;

varying vec3 world;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (hash(floor(world * 26.0)) > presence) {
		discard;
	}
	// Rounding can take the dot product past 1, and pow() of a negative number is undefined.
	float rim = pow(max(1.0 - abs(dot(NORMAL, VIEW)), 0.0), 1.76);
	float flow = 0.5 + 0.5 * sin(world.y * 9.0 - film_time * 8.0 + sin(world.x * 11.0 + film_time * 3.0) * 1.4);
	ALBEDO = ember * (0.10 + 0.22 * flow) + outline * rim * (1.5 + 0.5 * flow);
	ALPHA = 1.0;
}
