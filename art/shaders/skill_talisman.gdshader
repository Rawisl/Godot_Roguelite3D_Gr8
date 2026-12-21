shader_type spatial;
// The paper talismans of Spirit Talisman, one multimesh of subdivided quads. Instance custom data:
// x the glow of its runes (0 waiting in the fan, 1 in flight, above 1 for the last one), y a seed, z how
// far it has burnt (0 to 1), w how far it has appeared (0 to 1: first a thin streak of light, then the
// paper from the middle out). The instance colour tints the paper; its alpha is how far the paper
// curls. game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 paper_color : source_color = vec4(0.91, 0.81, 0.48, 1.0);
uniform vec4 edge_color : source_color = vec4(0.71, 0.54, 0.23, 1.0);
uniform vec4 rune_color : source_color = vec4(0.95, 0.54, 0.18, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.79, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.52, 0.12, 1.0);
// Brightness of a talisman in the fan, against 1 in flight.
uniform float waiting_light : hint_range(0.0, 1.0) = 0.8;
// Metres the ends of a talisman bend: at rest, and what a full curl adds.
uniform float rest_bend = 0.22;
uniform float curl_bend = 0.9;
uniform float game_time = 0.0;
// 1 lets the runes pulse, 0 keeps them still (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	float along = UV.y - 0.5;
	float flutter = sin(game_time * 6.0 + INSTANCE_CUSTOM.y * 40.0 + UV.y * 5.0) * 0.012;
	VERTEX.z += along * along * (rest_bend + COLOR.a * curl_bend) + flutter * flicker;
}

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 q = UV - 0.5;
	float glow = v_custom.x;
	float seed = v_custom.y;
	float burn = v_custom.z;
	float reveal = v_custom.w;
	float body = (1.0 - smoothstep(0.42, 0.47, abs(q.x))) * (1.0 - smoothstep(0.46, 0.49, abs(q.y)));
	float rim = max(smoothstep(0.3, 0.42, abs(q.x)), smoothstep(0.37, 0.46, abs(q.y)));
	// A spine down the middle and three bars across it; the middle bar comes and goes with the seed.
	float spine = step(abs(q.x), 0.045) * step(abs(q.y), 0.33);
	float bars = step(abs(q.x), 0.2) * (step(abs(q.y - 0.2), 0.028)
			+ step(abs(q.y), 0.028) * step(0.5, fract(seed * 7.0))
			+ step(abs(q.y + 0.2), 0.028));
	float rune = clamp(spine + bars, 0.0, 1.0);
	vec3 colour = mix(paper_color.rgb, edge_color.rgb, rim) * COLOR.rgb;
	colour = mix(colour, rune_color.rgb, rune);
	colour *= mix(waiting_light, 1.0, clamp(glow, 0.0, 1.0));
	// A soft light running down the rune: faint and slow while waiting, strong in flight.
	float run = exp(-pow((fract(UV.y - game_time * 0.45 - seed) - 0.5) * 5.0, 2.0)) * flicker;
	float lit = rune * (0.18 * run + clamp(glow, 0.0, 1.0) * 0.75 + max(glow - 1.0, 0.0));
	colour = mix(colour, core_color.rgb, clamp(lit, 0.0, 1.0));
	// Appearing: a thin streak grows down the middle, then the paper opens from the middle to its edges.
	float open = clamp((reveal - 0.3) / 0.7, 0.0, 1.0);
	float paper = body * step(max(abs(q.x), abs(q.y)), open * 0.52);
	float streak = (1.0 - smoothstep(0.02, 0.07, abs(q.x))) * step(abs(q.y), min(reveal / 0.3, 1.0) * 0.5)
			* (1.0 - open) * step(0.001, reveal);
	// Burning: the paper is eaten from its edges to the middle, with a bright orange front.
	float edge = max(abs(q.x), abs(q.y)) * 2.0 + (hash(floor(UV * vec2(9.0, 18.0)) + seed) - 0.5) * 0.3;
	float limit = 1.2 - burn * 1.35;
	float kept = step(edge, limit);
	float front = smoothstep(limit - 0.3, limit, edge) * step(0.001, burn);
	colour = mix(colour, ember_color.rgb, clamp(front + burn * 0.45, 0.0, 1.0));
	colour = mix(colour, core_color.rgb, streak);
	ALBEDO = colour;
	ALPHA = max(paper * kept, streak);
}
