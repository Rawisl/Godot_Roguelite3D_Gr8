shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

// A low-poly tongue of fire: the cone sways more the higher it goes.

uniform vec4 foot : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 head : source_color = vec4(1.0, 0.86, 0.45, 1.0);
uniform float height = 2.0;
uniform float sway = 0.22;

varying float rise;

void vertex() {
	rise = clamp(VERTEX.y / height, 0.0, 1.0);
	float phase = TIME * 5.0 + VERTEX.x * 3.0 + VERTEX.z * 2.0;
	VERTEX.x += sin(phase - VERTEX.y * 2.5) * sway * rise;
	VERTEX.z += cos(phase * 0.8 - VERTEX.y * 3.1) * sway * rise;
	VERTEX.y *= 1.0 + 0.08 * sin(phase * 1.7) * rise;
}

void fragment() {
	ALBEDO = mix(foot.rgb, head.rgb, rise) * 0.62 * (1.0 - rise * 0.55);
}
