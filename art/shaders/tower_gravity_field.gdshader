shader_type spatial;
// The pulling field of the Phao Trong Truong card: dark middle, arms that turn and run inwards, a rim at
// the radius that pulls. Runs on game_time, so it follows the game speed and holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 pit_color : source_color = vec4(0.06, 0.02, 0.14, 0.9);
uniform vec4 arm_color : source_color = vec4(0.62, 0.36, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform float radius = 2.5;
uniform float game_time = 0.0;
// 1 open, 0 gone.
uniform float fade = 1.0;

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float r = length(local_xz) / radius;
	float inside = 1.0 - smoothstep(0.96, 1.0, r);
	float angle = atan(local_xz.y, local_xz.x);
	// Arms wind towards the middle; rings run inwards over them.
	float arms = pow(0.5 + 0.5 * sin(angle * 4.0 + log(r + 0.05) * 6.0 + game_time * 9.0), 3.0);
	float rings = pow(0.5 + 0.5 * sin(r * 16.0 + game_time * 14.0), 6.0);
	float rim = smoothstep(0.86, 0.95, r) * inside;
	float light = clamp((arms * 0.75 + rings * 0.35) * smoothstep(0.12, 0.45, r), 0.0, 1.0);
	ALBEDO = mix(mix(pit_color.rgb, arm_color.rgb, light), rim_color.rgb, rim);
	ALPHA = inside * mix(pit_color.a * (1.0 - 0.55 * r), 0.95, max(light, rim)) * fade;
}
