shader_type spatial;
// The two rune pylons of Spirit Line: boxes drawn as one MultiMesh (INSTANCE_CUSTOM.x is the post's seed, so the
// two carry different runes), tapered toward the top. The sides are deep blue with rows of runes and a lit seam
// on each corner; the runes go out from the top row down as `remaining` falls from 1 to 0, so the pylons tell
// how much time is left. They build from the ground up: above `rise` only thin edges of light stand. `pulse`
// lights the runes for a moment as energy passes, and `eat` takes the pylon apart from the top down. game_time
// comes from the effect, so it holds on Pause.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 body_color : source_color = vec4(0.04, 0.11, 0.26, 1.0);
uniform vec4 rune_color : source_color = vec4(0.2, 0.75, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
// Height of the box in metres and the rows of runes on it.
uniform float post_height = 1.8;
uniform float post_width = 0.3;
// Width at the foot and at the top, as shares of the box's width.
uniform float foot_scale = 1.15;
uniform float top_scale = 0.62;
uniform int rows = 6;
uniform float remaining : hint_range(0.0, 1.0) = 1.0;
uniform float rise : hint_range(0.0, 1.0) = 1.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float eat : hint_range(0.0, 1.0) = 0.0;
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
	VERTEX.xz *= mix(foot_scale, top_scale, up_share);
}

void fragment() {
	float row_f = up_share * float(rows);
	float row = floor(min(row_f, float(rows) - 0.001));
	vec2 cell = vec2((face.x / post_width) + 0.5, fract(row_f));
	float seam = step(0.86, abs(cell.x - 0.5) * 2.0) * side_face;
	bool solid = up_share <= rise;
	if (up_share > 1.0 - eat || (!solid && (seam < 0.5 || rise <= 0.0))) {
		discard;
	}
	// A rune is lit while the time left reaches its row: the top rows go out first.
	float lit = step((row + 0.5) / float(rows), remaining);
	float pick = hash(vec2(row, seed));
	float vbar = step(0.42, cell.x) * step(cell.x, 0.58);
	float hbar = step(0.42, cell.y) * step(cell.y, 0.58) * step(0.25, cell.x) * step(cell.x, 0.75);
	float hook = step(cell.y, 0.5) * step(0.25, cell.x) * step(cell.x, 0.4) * step(0.55, pick);
	float rune = clamp(vbar + hbar * step(0.3, pick) + hook, 0.0, 1.0);
	rune *= step(0.1, cell.y) * step(cell.y, 0.9) * side_face;
	float shimmer = 1.0 + 0.15 * sin(game_time * 9.0 + row * 1.7 + seed * 3.0) * flicker;
	vec3 col = body_color.rgb * (0.7 + 0.6 * up_share);
	col += rune_color.rgb * rune * lit * shimmer * (0.9 + pulse);
	col += core_color.rgb * rune * lit * (vbar * 0.45 + pulse * 0.5);
	// A dim, unlit rune stays faintly visible.
	col += rune_color.rgb * rune * (1.0 - lit) * 0.08;
	col += rune_color.rgb * seam * (0.25 + 0.6 * lit);
	// The line where the pylon is building or coming apart.
	float front = step(abs(up_share - rise), 0.04) * step(rise, 0.999) + step(1.0 - eat - 0.05, up_share) * step(0.001, eat);
	col = mix(col, core_color.rgb, clamp(front, 0.0, 1.0));
	if (!solid) {
		col = rune_color.rgb;
	}
	ALBEDO = col;
	ALPHA = fade;
}
