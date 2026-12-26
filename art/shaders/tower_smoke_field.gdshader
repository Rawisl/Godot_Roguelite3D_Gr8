shader_type spatial;
// The ground under the Dan Khoi cloud: dim drifting smoke that thins out towards the radius that weakens, without a rim.
// Runs on game_time, so it follows the game speed and holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 smoke_color : source_color = vec4(0.23, 0.22, 0.27, 0.6);
uniform float radius = 3.0;
uniform float game_time = 0.0;
// 1 standing, 0 gone.
uniform float fade = 1.0;

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float r = length(local_xz) / radius;
	float drift = 0.5 + 0.25 * sin(local_xz.x * 2.1 + game_time * 0.9) + 0.25 * sin(local_xz.y * 2.6 - game_time * 0.7);
	// The drift also eats into the edge, so it never reads as a circle.
	float inside = 1.0 - smoothstep(0.45, 1.0, r + 0.18 * drift);
	ALBEDO = smoke_color.rgb;
	ALPHA = inside * smoke_color.a * (0.55 + 0.45 * drift) * fade;
}
