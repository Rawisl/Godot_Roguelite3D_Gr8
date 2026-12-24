shader_type canvas_item;
// The dark of the Night Blade's hunt, with a few soft holes left in it.

uniform vec2 area = vec2(1920.0, 1080.0);
uniform float darkness = 0.0;
// xy: centre in the same units as area; z: radius; w: how red it glows.
uniform vec4 holes[5];

void fragment() {
	vec2 at = UV * area;
	float dark = darkness;
	float red = 0.0;
	for (int i = 0; i < 5; i++) {
		if (holes[i].z > 0.0) {
			float gap = distance(at, holes[i].xy) / holes[i].z;
			dark *= smoothstep(0.45, 1.0, gap);
			red = max(red, holes[i].w * (1.0 - smoothstep(0.1, 0.55, gap)) * darkness);
		}
	}
	COLOR = vec4(mix(vec3(0.01, 0.01, 0.05), vec3(1.0, 0.06, 0.04), red), max(dark, red * 0.85));
}
