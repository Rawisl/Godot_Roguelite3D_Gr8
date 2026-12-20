shader_type spatial;
// The two rune posts of Spirit Line: boxes drawn as one MultiMesh (INSTANCE_CUSTOM.x is the post's seed, so the
// two carry different runes). The sides are deep green with rows of jade runes; the runes go out from the top
// row down as `remaining` falls from 1 to 0, so the posts tell how much time is left. `rise` lifts the post out
// of the ground at the start and `fade` dims it. game_time comes from the effect, so it holds on Pause.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 body_color : source_color = vec4(0.03, 0.17, 0.12, 1.0);
uniform vec4 rune_color : source_color = vec4(0.25, 0.85, 0.6, 1.0);
uniform vec4 core_color : source_color = vec4(0.9, 1.0, 0.95, 1.0);
// Height of the box in metres and the rows of runes on it.
uniform float post_height = 1.8;
uniform float post_width = 0.3;
uniform int rows = 6;
uniform float remaining : hint_range(0.0, 1.0) = 1.0;
uniform float rise : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
// 1 lets the runes shimmer, 0 keeps them still (Reduce flashing).
uniform float flicker = 1.0;

varying vec2 face;
varying float seed;
varying float up_share;
varying float side_face;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	up_share = clamp((VERTEX.y + post_height * 0.5) / post_height, 0.0, 1.0);
	bool along_x = abs(NORMAL.x) > 0.5;
	face = vec2(along_x ? VERTEX.z * sign(NORMAL.x) : -VERTEX.x * sign(NORMAL.z), VERTEX.y);
	side_face = abs(NORMAL.y) > 0.5 ? 0.0 : 1.0;
}

void fragment() {
	if (up_share > rise) {
		discard;
	}
	float row_f = up_share * float(rows);
	float row = floor(min(row_f, float(rows) - 0.001));
	vec2 cell = vec2((face.x / post_width) + 0.5, fract(row_f));
	// A rune is lit while the time left reaches its row: the top rows go out first.
	float lit = step((row + 0.5) / float(rows), remaining);
	float pick = hash(vec2(row, seed));
	float vbar = step(0.42, cell.x) * step(cell.x, 0.58);
	float hbar = step(0.42, cell.y) * step(cell.y, 0.58) * step(0.25, cell.x) * step(cell.x, 0.75);
	float hook = step(cell.y, 0.5) * step(0.25, cell.x) * step(cell.x, 0.4) * step(0.55, pick);
	float rune = clamp(vbar + hbar * step(0.3, pick) + hook, 0.0, 1.0);
	rune *= step(0.1, cell.y) * step(cell.y, 0.9) * side_face;
	float shimmer = 1.0 + 0.15 * sin(game_time * 9.0 + row * 1.7 + seed * 3.0) * flicker;
	vec3 col = body_color.rgb * (0.7 + 0.5 * up_share);
	col += rune_color.rgb * rune * lit * shimmer * 0.9;
	col += core_color.rgb * rune * lit * vbar * 0.5;
	// A dim, unlit rune stays faintly visible.
	col += rune_color.rgb * rune * (1.0 - lit) * 0.08;
	ALBEDO = col;
	ALPHA = fade;
}
