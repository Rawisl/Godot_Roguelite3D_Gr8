shader_type spatial;
render_mode unshaded, cull_disabled;

// The turning gate at the back of the rift.

uniform vec4 core : source_color = vec4(0.0, 0.018, 0.04, 1.0);
uniform vec4 arm : source_color = vec4(0.12, 0.432, 0.85, 1.0);
uniform vec4 rim : source_color = vec4(0.45, 0.622, 1.0, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float edge = 0.93 + 0.05 * sin(angle * 7.0 + TIME * 1.3) + 0.03 * sin(angle * 13.0 - TIME * 2.1);
	if (radius > edge) {
		discard;
	}
	float swirl = sin(angle * 3.0 + radius * 9.0 - TIME * 1.4);
	float fine = sin(angle * 7.0 - radius * 17.0 + TIME * 0.9);
	float arms = smoothstep(0.15, 0.95, swirl * 0.7 + fine * 0.3) * smoothstep(0.08, 0.55, radius);
	vec3 color = mix(core.rgb, arm.rgb, arms);
	color = mix(color, rim.rgb, smoothstep(edge - 0.2, edge, radius));
	ALBEDO = color;
}
