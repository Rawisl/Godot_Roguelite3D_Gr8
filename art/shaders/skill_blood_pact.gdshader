shader_type spatial;
// The crystal spikes of Blood Pact, one multimesh of a five-sided spike (UV: u across a facet, v up it).
// Each instance sets, in its custom data, x: how far it has cracked and crumbled (0 whole, 1 gone),
// y: a seed that varies the cracks, z: how strong the multiplier of the cast is (0 at x1, 1 at the top);
// the stronger, the brighter the core of every facet and the more veins of light run up inside. The instance
// colour's alpha fades it. Facets are shaded flat from a fixed light, darker toward their edges, with a thin
// sharp gold line on the edge itself. Cracks start in the lit middle and run out to the edges.
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

uniform vec4 body_dark : source_color = vec4(0.18, 0.09, 0.02, 1.0);
uniform vec4 body_color : source_color = vec4(0.72, 0.43, 0.08, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.76, 0.24, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.74, 1.0);
// Brightness of the core at x1, against 1 at the top multiplier.
uniform float core_base : hint_range(0.0, 1.0) = 0.3;
// 1 keeps the core's full light, 0 lowers it (Reduce flashing).
uniform float flicker = 1.0;
uniform float game_time = 0.0;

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
	// Distance to the nearest side of the facet triangle, 0 on an edge and 1 in the middle.
	float edge_d = min(UV.x - 0.5 * UV.y, 1.0 - 0.5 * UV.y - UV.x) / (0.5 * (1.0 - UV.y) + 0.001);
	float n = value_noise(UV * vec2(5.0, 7.0) + seed * 13.0);
	float gone = crumble * 1.2 - 0.1;
	if (crumble > 0.3 && n < (gone - 0.3) * 1.5) {
		discard;
	}
	float light = 0.55 + 0.45 * dot(normalize(v_normal), normalize(vec3(0.4, 0.8, 0.3)));
	float rim = 1.0 - smoothstep(0.0, 0.1, edge_d);
	float core = smoothstep(0.35, 1.0, edge_d) * (1.0 - UV.y * 0.7);
	float glow = (core_base + (1.0 - core_base) * power) * mix(0.55, 1.0, flicker);
	// Veins of light climbing inside, more of them the stronger the cast.
	float strands = 1.0 + floor(power * 3.0);
	float path = UV.x * strands * 2.0 + 0.35 * sin(UV.y * 11.0 + seed * 20.0);
	float vein = (1.0 - smoothstep(0.03, 0.09, abs(fract(path) - 0.5))) * step(0.06, edge_d)
			* (0.45 + 0.55 * pow(fract(UV.y * 1.5 - game_time * 1.6 + seed), 3.0));
	vec3 colour = mix(body_dark.rgb, body_color.rgb, light * (0.35 + 0.65 * UV.y) * smoothstep(0.0, 0.6, edge_d));
	colour = mix(colour, core_color.rgb, clamp(core * glow + vein * (0.35 + 0.65 * power), 0.0, 1.0));
	colour = mix(colour, rim_color.rgb, rim * (0.7 + 0.3 * power));
	// Cracks: from the middle of the facet out to its edges as it breaks.
	float crack_line = 1.0 - smoothstep(0.0, 0.05, abs(value_noise(UV * vec2(4.0, 6.0) + seed * 7.0 + 3.0) - 0.5));
	float reached = step(1.0 - edge_d, crumble * 3.0);
	float crack = crack_line * reached * step(0.001, crumble);
	colour = mix(colour, core_color.rgb, crack);
	ALBEDO = colour;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.75, 1.0, crumble));
}
