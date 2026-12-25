shader_type spatial;
// Cracks that spread through a circle of ground while something heavy gathers, or veins that close in on its middle.
// Local metres.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script (demon_ground_sign.gd): metres, then 0 to 1 over its time, seconds, and 1 to 0 as it lets go.
uniform float reach = 3.0;
uniform float share = 0.0;
uniform float age = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float crack_width = 0.09;
uniform float cracks_per_turn = 9.0;
// 0 spreads from the middle, 1 closes in from the edge.
uniform float inward : hint_range(0.0, 1.0) = 0.0;
// The ground torn open in the middle at the end, as a share of the reach.
uniform float hole : hint_range(0.0, 1.0) = 0.0;
uniform float run_speed = 2.0;
uniform float pulse_gap = 1.2;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Metres to the nearest crack.
float crack_gap(vec2 p, float r) {
	float turn = atan(p.x, p.y) / 6.2831853 + (noise(vec2(r * 1.6, seed)) - 0.5) * 0.12;
	float cell = turn * cracks_per_turn;
	float id = mod(floor(cell), cracks_per_turn);
	float middle = 0.3 + 0.4 * hash(vec2(id, seed));
	float gap = abs(fract(cell) - middle) / cracks_per_turn * 6.2831853 * r;
	return r < reach * mix(0.7, 1.0, hash(vec2(id, seed + 7.0))) ? gap : 9.0;
}

void fragment() {
	float r = length(at);
	float gap = crack_gap(at, r);
	float front = reach * share;
	float shown = inward > 0.5 ? smoothstep(-0.3, 0.0, r - reach + front) : 1.0 - smoothstep(-0.3, 0.0, r - front);
	float thin = crack_width * mix(1.0, 0.45, r / reach);
	float crack = (1.0 - smoothstep(thin * 0.6, thin, gap)) * shown;
	float halo = (1.0 - smoothstep(0.0, thin * 2.6, gap)) * shown;
	float along = inward > 0.5 ? reach - r : r;
	float pulse = smoothstep(0.5, 0.95, fract((along - age * run_speed) / pulse_gap));

	vec3 color = mix(glow_color.rgb, ink_color.rgb, crack * (1.0 - pulse));
	color = mix(color, core_color.rgb, crack * pulse * share);
	float alpha = max(crack * 0.9, halo * mix(0.25, 0.6, share));
	if (hole > 0.0) {
		float ragged = (noise(vec2(atan(at.x, at.y) * 3.0 + 20.0, seed)) - 0.5) * 0.35;
		float edge = hole * reach * share * (1.0 + ragged) - r;
		float open = smoothstep(0.0, 0.06, edge);
		float lip = open * (1.0 - smoothstep(0.06, 0.3, edge));
		color = mix(color, mix(ink_color.rgb, glow_color.rgb, lip), open);
		alpha = max(alpha, open * 0.95);
	}
	ALBEDO = color;
	ALPHA = alpha * (1.0 - smoothstep(reach - 0.1, reach, r)) * fade;
}
