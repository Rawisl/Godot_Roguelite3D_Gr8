shader_type spatial;
// The surface of a demon portal: arms of light turning into a dark middle.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.03, 0.0, 0.06, 0.95);
uniform vec4 arm_color : source_color = vec4(0.75, 0.2, 1.0, 1.0);
uniform float arms = 3.0;
uniform float twist = 7.0;
uniform float speed = 1.6;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl = 0.5 + 0.5 * sin(a * arms + r * twist - TIME * speed);
	float glow = pow(swirl, 3.0) * smoothstep(0.1, 0.9, r);
	vec4 c = mix(core_color, arm_color, glow);
	ALBEDO = c.rgb;
	ALPHA = c.a * (1.0 - smoothstep(0.92, 1.0, r));
}
