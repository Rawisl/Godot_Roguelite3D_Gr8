shader_type spatial;
// A low wall of blood that runs outward (BloodWave, on AbyssShapes.shock): it stands up in tongues, thins at its crest until
// it tears, and falls.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
// Set by the script.
uniform float left = 1.0;
uniform float seed = 0.0;

varying float crest;
varying vec2 round_it;
varying float out_there;

void vertex() {
	crest = UV.y;
	round_it = normalize(VERTEX.xz + 0.0001);
	out_there = length(VERTEX.xz);
	float tongue = textureLod(flow_map, round_it * 0.8 + seed, 1.0).b;
	VERTEX.y *= 0.25 + 1.35 * tongue * tongue;
	VERTEX.xz += round_it * crest * (tongue - 0.4) * 0.12;
}

void fragment() {
	vec4 flow = flowing(vec2(round_it.x + round_it.y * 0.7, round_it.y - round_it.x * 0.4) * 1.5 + vec2(0.0, crest * 0.35 + out_there * 0.5) + seed, vec2(0.0, (1.0 - left) * 0.3));
	float body = smoothstep(0.0, 0.18, left * 1.25 - crest * 0.75 - (1.0 - flow.z) * 0.62);
	// Behind the crest it is only strings that are dragged along, and none far behind.
	float behind = 1.0 - smoothstep(0.62, 0.92, out_there);
	body *= mix(1.0, smoothstep(0.35, 0.8, flow.w + flow.z * 0.4) * (1.0 - behind), smoothstep(0.0, 0.35, behind));
	vec3 n = normalize(NORMAL + vec3(flow.xy * 1.1 * rough_flow, 0.0));
	vec3 color = wet(glow_color.rgb * mix(0.42, 0.8, crest) * (0.55 + flow.z * 0.6), ink_color.rgb, core_color.rgb, n, VIEW, normalize((VIEW_MATRIX * vec4(0.35, 0.85, 0.4, 0.0)).xyz));
	// Light comes through where it is thin.
	ALBEDO = color + glow_color.rgb * crest * crest * 0.35;
	ALPHA = body * mix(0.96, 0.7, crest) * smoothstep(0.0, 0.2, left);
}
