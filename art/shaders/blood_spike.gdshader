shader_type spatial;
// Thorns of blood (BloodSpikes), all of one blow in one mesh. Each begins as a bulge on the ground, is drawn out, sets hard and
// uneven, and sinks back into a puddle. The lights of the field fall on it; while it is wet it glows from inside.
// INSTANCE_CUSTOM: x game seconds until it starts, y how pale it is, z a number of its own.
render_mode blend_mix, cull_back, shadows_disabled, specular_schlick_ggx;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform vec4 ink_color : source_color = vec4(0.16, 0.01, 0.04, 1.0);
#include "res://art/shaders/blood_wet.gdshaderinc"
uniform float gather_time = 0.07;
uniform float rise_time = 0.1;
uniform float stand_time = 0.3;
uniform float sink_time = 0.4;
// Set by the script.
uniform float age = 0.0;

varying float up;
varying float hard;
varying float fresh;
varying float pale;
varying float own;
varying vec2 skin;
varying float gone;

void vertex() {
	float t = age - INSTANCE_CUSTOM.x;
	own = INSTANCE_CUSTOM.z;
	float gather = clamp(t / gather_time, 0.0, 1.0);
	float rise = clamp((t - gather_time) / rise_time, 0.0, 1.0);
	float sink = clamp((t - gather_time - rise_time - stand_time) / sink_time, 0.0, 1.0);
	hard = clamp((t - gather_time - rise_time) / 0.12, 0.0, 1.0) * (1.0 - sink);
	fresh = 1.0 - clamp((t - gather_time - rise_time) / 0.14, 0.0, 1.0);
	pale = INSTANCE_CUSTOM.y;
	up = clamp(VERTEX.y, 0.0, 1.0);
	skin = vec2(UV.x * 0.5 + own * 3.7, VERTEX.y * 0.55 + own * 1.9);
	// Drawn past its height, then back to it.
	float tall = 0.14 * gather + 0.86 * rise + 0.2 * sin(rise * 3.14159);
	tall *= 1.0 - sink * sink;
	gone = sink;
	float wide = gather * mix(1.7, 1.0, rise) * (1.0 + sink * 0.5);
	// No two are alike: lumps, knots, a crooked way up.
	float lump = textureLod(flow_map, vec2(UV.x + own * 5.0, VERTEX.y * 0.8 + own), 1.0).b - 0.5;
	wide *= 1.0 + lump * 0.9;
	vec2 crook = vec2(sin(up * 5.0 + own * 20.0), cos(up * 4.0 + own * 31.0)) * 0.07 * up;
	float soft = (1.0 - hard) * 0.08 * sin(up * 9.0 + t * 26.0 + own * 9.0) * up;
	VERTEX = vec3(VERTEX.x * wide + soft + crook.x, VERTEX.y * tall, VERTEX.z * wide + crook.y) * step(0.0, t);
}

void fragment() {
	vec4 flow = texture(flow_map, skin);
	// It is eaten away as it sinks; the puddle takes what is left.
	if (flow.b < gone * 1.35 - 0.25) {
		discard;
	}
	NORMAL = normalize(NORMAL + vec3((flow.rg - 0.5) * 2.2 * rough_flow, 0.0));
	float turned = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(glow_color.rgb * mix(0.3, 0.7, fresh), mix(ink_color.rgb, glow_color.rgb * 0.45, flow.b), hard);
	ROUGHNESS = mix(0.12, 0.3, hard);
	SPECULAR = 0.8;
	// Thin at the tip and at the edges, light goes through it.
	EMISSION = glow_color.rgb * (fresh * 0.4 + 0.05 + turned * 0.22 + up * up * 0.22 * hard) + core_color.rgb * flow.a * up * pale * 0.22;
}
