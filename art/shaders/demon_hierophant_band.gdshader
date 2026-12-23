shader_type spatial;
// One band of the last rite (BloodPulse): bright at both edges, dark between them, so that two bands never read as one
// red sheet. A front runs over it from the inner edge to the outer one. Laid on a flat ring, in metres from its middle.
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.1, 0.2, 1.0);
uniform vec4 core_color : source_color = vec4(0.16, 0.0, 0.04, 0.5);
uniform vec4 passed_color : source_color = vec4(0.85, 0.03, 0.12, 0.6);
uniform vec4 front_color : source_color = vec4(1.0, 0.62, 0.66, 1.0);
// Metres.
uniform float rim_width = 0.16;
uniform float front_width = 0.2;
// Set per mesh, metres but for the last.
uniform float inner = 1.0;
uniform float outer = 2.0;
uniform float front = 0.0;
uniform float fade = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float r = length(at);
	float edge = min(r - inner, outer - r);
	float rim = 1.0 - smoothstep(rim_width * 0.6, rim_width, edge);
	float line = 1.0 - smoothstep(front_width * 0.4, front_width, abs(r - front));
	vec4 c = mix(core_color, passed_color, 1.0 - smoothstep(front - 0.4, front, r));
	c = mix(c, rim_color, rim);
	c = mix(c, front_color, line);
	ALBEDO = c.rgb;
	ALPHA = c.a * fade;
}
