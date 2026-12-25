shader_type spatial;
// The blood in a dish: thick, stirred, beating like a heart. With every beat a swell runs out over it.
render_mode unshaded, blend_mix, cull_back, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
// Metres from the middle to the edge.
uniform float radius = 0.7;
// Set by the script.
uniform float clock = 0.0;
uniform float beat = 0.0;
uniform float bright = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
	float r = length(at) / radius;
	float lump = textureLod(flow_map, at * 0.35 + vec2(clock * 0.06, -clock * 0.045), 2.0).b;
	VERTEX.y += (1.0 - r) * (beat * 0.1 + (lump - 0.4) * 0.12) + 0.04 * sin(r * 9.0 - clock * 5.0) * beat;
}

void fragment() {
	float r = length(at) / radius;
	// Stirred slowly round.
	float angle = clock * 0.35 + (1.0 - r) * 1.6;
	vec2 p = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * at;
	vec4 flow = flowing(p * 0.55, vec2(clock * 0.045, clock * 0.03));
	float swell = 1.0 - smoothstep(0.0, 0.25, abs(r - (1.0 - beat) * 1.15));
	vec2 lean = flow.xy * 1.0 * rough_flow + at / max(length(at), 0.01) * swell * 0.8;
	vec3 n = normalize((VIEW_MATRIX * vec4(lean.x, 1.0, lean.y, 0.0)).xyz);
	vec3 color = wet(glow_color.rgb * (0.55 + bright * 0.25), ink_color.rgb, core_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	color += glow_color.rgb * (flow.w * (0.25 + bright * 0.5) + swell * 0.3);
	float heart = (1.0 - smoothstep(0.0, 0.8, r)) * clamp(bright * 0.42 + beat * (0.1 + bright * 0.3), 0.0, 1.0);
	ALBEDO = mix(color, core_color.rgb, heart * (0.35 + flow.z * 0.6));
}
