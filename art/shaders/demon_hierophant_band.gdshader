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
// 0 thin, 1 with signs along its outer edge, 2 streaked like a wall that stands, 3 with a burning core.
uniform float kind = 0.0;

varying vec2 at;

#include "res://art/shaders/blood_wet.gdshaderinc"

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float r = length(at);
	vec2 out_way = at / max(r, 0.01);
	vec4 blood = flowing(at * 0.17, -out_way * front * 0.03);
	vec4 drawn = textureLod(flow_map, out_way * 0.55 + r * 0.02, 2.5);
	float edge = min(r - inner, outer - r) + (0.5 - blood.z) * 0.22;
	float rim = 1.0 - smoothstep(rim_width * 0.6, rim_width, edge);
	float crest = front + (drawn.b - 0.5) * 0.7 + (blood.z - 0.5) * 0.18;
	float line = (1.0 - smoothstep(front_width * 0.2, front_width * (0.4 + drawn.b), abs(r - crest)));
	// Blood that runs, not paint: thick and thin places, drawn out along the way it spreads.
	float run = clamp(blood.z * 0.6 + drawn.b * 0.4 + blood.w * 0.25, 0.0, 1.0);
	vec4 passed = vec4(mix(core_color.rgb, passed_color.rgb, 0.25 + 0.75 * run), passed_color.a * (0.45 + 0.75 * run));
	vec4 c = mix(core_color * vec4(1.0, 1.0, 1.0, 0.6 + 0.6 * run), passed, 1.0 - smoothstep(front - 0.4 - run, front, r));
	c = mix(c, rim_color, rim);
	c = mix(c, mix(passed_color, front_color, 0.35 + 0.65 * drawn.b), line);
	float turn = atan(at.y, at.x) / 6.28318 + 0.5;
	if (kind > 0.5 && kind < 1.5) {
		// Signs as long as they are wide, however wide the band runs.
		float count = floor(6.28318 * outer / 1.1);
		float cell = turn * count;
		vec2 q = vec2((fract(cell) - 0.5) * 2.4, (outer - 0.75 - r) / 0.42);
		float own = fract(sin(floor(cell) * 91.7 + 3.1) * 4375.5);
		float bar = min(abs(q.x - 0.5 + own), abs(q.y - q.x * (own * 2.2 - 1.1)));
		float sign_line = (1.0 - smoothstep(0.1, 0.22, bar)) * step(abs(q.x), 0.85) * step(abs(q.y), 1.0);
		c = mix(c, rim_color, sign_line);
	}
	if (kind > 1.5) {
		float streak = pow(0.5 + 0.5 * sin(turn * 6.28318 * 46.0 + sin(r * 3.0) * 2.0), 3.0);
		c = mix(c, passed_color, streak * 0.55);
	}
	if (kind > 2.5) {
		float core = 1.0 - smoothstep(0.0, 0.5, abs(r - (inner + outer) * 0.5));
		c = mix(c, front_color, core * 0.65);
	}
	// The front stands up as a swell; everywhere light lies on what is wet.
	float swell = 1.0 - smoothstep(0.0, 0.7, abs(r - crest));
	vec2 lean = blood.xy * 1.2 + out_way * swell * sign(r - crest) * 0.9;
	vec3 n = normalize((VIEW_MATRIX * vec4(lean.x, 1.0, lean.y, 0.0)).xyz);
	vec3 sky = normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz);
	ALBEDO = mix(wet(c.rgb, c.rgb * 0.25, front_color.rgb, n, VIEW, sky), c.rgb, 0.25);
	// As it goes it breaks up where it is thinnest.
	ALPHA = clamp(c.a, 0.0, 1.0) * smoothstep(1.0 - fade - 0.25, 1.0 - fade + 0.1, run + 0.15);
}
