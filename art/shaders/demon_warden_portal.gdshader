shader_type spatial;
// The open portal of a Portal Warden: rings of light turning against each other round a deep dark middle. A pulse runs
// once round the rim when it has settled.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.03, 0.0, 0.06, 0.95);
uniform vec4 arm_color : source_color = vec4(0.75, 0.2, 1.0, 1.0);
uniform vec4 pulse_color : source_color = vec4(0.96, 0.86, 1.0, 1.0);
uniform float arms = 3.0;
uniform float twist = 7.0;
uniform float speed = 1.6;
uniform float rings = 3.0;
// Brightness once the pulse is over.
uniform float idle : hint_range(0.0, 1.0) = 0.75;
// Set by the script: its own clock, and how far round the pulse is, 0 before and 1 when it is over.
uniform float clock = 0.0;
uniform float pulse = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	// Every other ring turns the other way.
	float way = mod(floor(r * rings), 2.0) * 2.0 - 1.0;
	float swirl = 0.5 + 0.5 * sin(a * arms + r * twist - clock * speed * way);
	float seam = smoothstep(0.0, 0.12, fract(r * rings)) * (1.0 - smoothstep(0.88, 1.0, fract(r * rings)));
	float glow = pow(swirl, 3.0) * mix(0.4, 1.0, seam) * smoothstep(0.2, 0.9, r);
	float rim = smoothstep(0.76, 0.9, r);
	glow = max(glow, rim * 0.8) * mix(1.0, idle, smoothstep(0.7, 1.0, pulse));
	float behind = pulse - fract(a / 6.2831853 + 0.5);
	float run = step(0.0, behind) * (1.0 - smoothstep(0.0, 0.3, behind)) * rim * (1.0 - step(1.0, pulse));
	vec4 c = mix(core_color, arm_color, clamp(glow, 0.0, 1.0));
	ALBEDO = mix(c.rgb, pulse_color.rgb, run);
	ALPHA = c.a * (1.0 - smoothstep(0.92, 1.0, r));
}
