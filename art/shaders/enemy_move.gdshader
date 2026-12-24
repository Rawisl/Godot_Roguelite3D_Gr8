shader_type spatial;
// The big flat-faceted shapes of the regular enemies' blows: slash arcs, thrusts, cuts and marks on the
// ground. UV.x runs along the blow from its start to its end, UV.y from the dark core (0) to the bright
// edge (1). head travels 0..1 as the blow goes out and on past 1 as it goes away tail first; breakup
// knocks whole facets out, so the shape falls apart in pieces.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.4, 0.45, 0.5, 0.9);
uniform vec4 edge_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);
// Rim of an elite's blow; elite is 1 for one.
uniform vec4 elite_color : source_color = vec4(0.7, 0.35, 1.0, 1.0);
uniform float elite : hint_range(0.0, 1.0) = 0.0;
// Where the bright edge starts across the shape.
uniform float edge_at : hint_range(0.0, 1.0) = 0.62;
uniform float facets = 12.0;
// Share of each facet left empty: 0 is a whole shape, more a row of dashes.
uniform float gap : hint_range(0.0, 1.0) = 0.0;
uniform float head = 1.0;
uniform float tail = 1.0;
uniform float breakup : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float behind = head - UV.x;
	float left = 1.0 - behind / max(tail, 0.001);
	float along = UV.x * facets;
	bool edge = UV.y >= edge_at;
	float shade = hash(vec2(floor(along) + seed, edge ? 1.0 : 0.0));
	if (behind < 0.0 || left <= 0.0 || fract(along) < gap || shade < breakup) {
		discard;
	}
	vec4 color = edge ? edge_color : vec4(core_color.rgb * (0.8 + 0.4 * shade), core_color.a);
	if (UV.y > 0.86) {
		color.rgb = mix(color.rgb, elite_color.rgb, elite);
	}
	ALBEDO = color.rgb;
	ALPHA = color.a * smoothstep(0.0, 0.35, left);
}
