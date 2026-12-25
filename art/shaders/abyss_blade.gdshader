shader_type spatial;
// Body of a cut of the abyss (AbyssBlade): a solid blade, white-hot at its edge, through red to a dark spine and a torn
// inner side. It runs out along the stroke, then breaks up in flakes that burn at their rims.
render_mode unshaded, blend_mix, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
// Between the edge and the body: hotter than the body.
uniform float heat : hint_range(1.0, 4.0) = 2.0;
// Where the colours turn, as shares of the way in from the edge.
uniform float core_width : hint_range(0.0, 1.0) = 0.14;
uniform float ink_from : hint_range(0.0, 1.0) = 0.5;
uniform float torn : hint_range(0.0, 1.0) = 0.6;
// How much of the stroke behind the edge stays while it runs.
uniform float tail : hint_range(0.1, 2.0) = 1.1;
// How far its rim wavers, in metres: the violet copy's cut is not quite there.
uniform float waver = 0.0;
// Set by the script.
uniform float side = 1.0;
uniform float share = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform float clock = 0.0;

varying vec3 facet;

void vertex() {
	facet = NORMAL;
	VERTEX += NORMAL * waver * sin(UV.x * 38.0 + clock * 21.0);
	VERTEX.xz *= 1.0 + waver * 0.12 * sin(UV.x * 23.0 - clock * 17.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float done = side > 0.0 ? UV.x : 1.0 - UV.x;
	float behind = share * 1.02 - done;
	float flake = noise(vec2(done * 26.0 + seed, UV.y * 5.0)) * 0.65 + noise(vec2(done * 61.0, UV.y * 11.0 + seed)) * 0.35;
	// Streaks drawn out along the stroke: they tear the inner side and break up every edge between two colours.
	float streak = noise(vec2(done * 4.0 + seed, UV.y * 13.0 - clock * 4.0)) * 0.6 + noise(vec2(done * 9.0, UV.y * 37.0 + seed)) * 0.4;
	float ragged = 1.0 - torn * streak * smoothstep(0.35, 1.0, UV.y);
	float gone = 1.0 - fade + clamp(behind / tail, 0.0, 1.0) * 0.35;
	if (behind < 0.0 || UV.y > ragged || flake < gone) {
		discard;
	}
	float lit = 0.7 + 0.3 * dot(normalize(facet), normalize(vec3(0.3, 0.9, 0.35)));
	// Where the stroke is old it has cooled: the edge is only white near the tip, the rest of it red, its start black.
	float cooled = clamp(behind / tail, 0.0, 1.0);
	float depth = UV.y + (streak - 0.5) * 0.3 + cooled * 0.32;
	vec3 hot = min(glow_color.rgb * heat + vec3(0.12, 0.03, 0.0), vec3(1.0));
	vec3 color = mix(core_color.rgb, hot, smoothstep(core_width, core_width + 0.05, depth));
	color = mix(color, glow_color.rgb * lit, smoothstep(ink_from * 0.6, ink_from * 0.6 + 0.07, depth));
	color = mix(color, mix(ink_color.rgb, glow_color.rgb, 0.22) * lit, smoothstep(ink_from, ink_from + 0.09, depth));
	// A few threads of light still run through the dark part.
	float thread = smoothstep(0.8, 0.88, noise(vec2(done * 3.0 + seed, UV.y * 44.0 - clock * 3.0)));
	color = mix(color, hot, thread * 0.75 * (1.0 - cooled));
	color = mix(color, core_color.rgb, (1.0 - smoothstep(0.0, 0.05, behind)) * step(share, 0.999));
	color = mix(color, hot, (1.0 - smoothstep(0.0, 0.1, flake - gone)) * step(0.02, gone));
	ALBEDO = color;
	ALPHA = mix(0.96, 0.72, smoothstep(ink_from, 1.0, UV.y));
}
