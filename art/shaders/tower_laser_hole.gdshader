shader_type spatial;
// The hole the Phao Laser card burns into the ground: a dark pit with glowing cracks and a molten rim
// at the radius. Runs on game_time, so it follows the game speed and holds on Pause.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 pit_color : source_color = vec4(0.08, 0.03, 0.02, 0.94);
uniform vec4 hot_color : source_color = vec4(1.0, 0.48, 0.15, 1.0);
uniform vec4 white_color : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform float radius = 1.5;
uniform float game_time = 0.0;
// 1 freshly burnt, 0 gone.
uniform float fade = 1.0;

varying vec2 local_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), s.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), s.x), s.y);
}

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	// A ragged edge that stays within the radius that burns.
	float r = length(local_xz) / radius + 0.16 * value_noise(local_xz * 3.5);
	float inside = 1.0 - smoothstep(0.94, 1.0, r);
	float rim = smoothstep(0.62, 0.92, r) * inside;
	float n = value_noise(local_xz * 4.0 + vec2(0.0, game_time * 0.5));
	float crack = 1.0 - smoothstep(0.0, 0.09, abs(n - 0.5));
	float heat = clamp(rim * (0.7 + 0.6 * n) + crack * 0.8 * inside, 0.0, 1.0);
	ALBEDO = mix(pit_color.rgb, mix(hot_color.rgb, white_color.rgb, heat * heat), heat * mix(0.35, 1.0, fade));
	ALPHA = inside * mix(pit_color.a, 1.0, heat) * smoothstep(0.0, 0.35, fade);
}
