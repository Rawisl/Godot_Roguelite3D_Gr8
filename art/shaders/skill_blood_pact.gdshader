shader_type spatial;
// The crystal spikes of Blood Pact, one multimesh of a five-sided spike (UV: u across a facet, v up it).
// Each instance sets, in its custom data, x: how far it has cracked and crumbled (0 whole, 1 gone),
// y: a seed that varies the cracks, z: how strong the multiplier of the cast is (0 at x1, 1 at the top);
// the stronger, the brighter the gold core of every facet. The instance colour's alpha fades it.
// Facets are shaded flat from a fixed light; the edges between them are gold.
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

uniform vec4 body_dark : source_color = vec4(0.07, 0.03, 0.12, 1.0);
uniform vec4 body_color : source_color = vec4(0.43, 0.16, 0.49, 1.0);
uniform vec4 rim_color : source_color = vec4(0.91, 0.72, 0.29, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.91, 0.66, 1.0);
// Brightness of the core at x1, against 1 at the top multiplier.
uniform float core_base : hint_range(0.0, 1.0) = 0.3;
// 1 keeps the core's full light, 0 lowers it (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_custom;
varying vec3 v_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), local.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), local.x), local.y);
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float crumble = v_custom.x;
	float seed = v_custom.y;
	float power = v_custom.z;
	float n = value_noise(UV * vec2(5.0, 7.0) + seed * 13.0);
	float gone = crumble * 1.1;
	if (n < gone) {
		discard;
	}
	float burn = (1.0 - smoothstep(0.0, 0.08, n - gone)) * step(0.001, crumble);
	float light = 0.55 + 0.45 * dot(normalize(v_normal), normalize(vec3(0.4, 0.8, 0.3)));
	// Distance to the nearest side of the facet triangle, 0 on an edge and 1 in the middle.
	float edge_d = min(UV.x - 0.5 * UV.y, 1.0 - 0.5 * UV.y - UV.x) / (0.5 * (1.0 - UV.y) + 0.001);
	float rim = 1.0 - smoothstep(0.0, 0.22, edge_d);
	float core = smoothstep(0.45, 1.0, edge_d) * (1.0 - UV.y);
	float crack = (1.0 - smoothstep(0.0, 0.05, abs(value_noise(UV * vec2(4.0, 6.0) + seed * 7.0 + 3.0) - 0.5)))
			* smoothstep(0.0, 0.25, crumble);
	vec3 colour = mix(body_dark.rgb, body_color.rgb, light * (0.45 + 0.55 * UV.y));
	float glow = (core_base + (1.0 - core_base) * power) * mix(0.55, 1.0, flicker);
	colour = mix(colour, core_color.rgb, core * glow);
	colour = mix(colour, rim_color.rgb, rim * (0.55 + 0.35 * power));
	colour = mix(colour, body_dark.rgb, crack * 0.85);
	colour = mix(colour, rim_color.rgb, burn);
	ALBEDO = colour;
	ALPHA = COLOR.a;
}
