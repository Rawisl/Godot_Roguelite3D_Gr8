shader_type spatial;
// The halo of the Elemental Resonance: a ring of fire standing behind the commander, one half steel orange, the other arcane violet,
// each chasing the other round. Runes turn inside it. Drawn on a flat ring (UV.x round, UV.y from the inner edge out), so the middle
// costs nothing. Added to what is behind.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 first_color : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform vec4 second_color : source_color = vec4(0.85, 0.4, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.92, 0.95, 1.0);
uniform sampler2D matter : filter_linear_mipmap, repeat_enable;
uniform sampler2D marks : filter_linear_mipmap, repeat_enable;
uniform float show : hint_range(0.0, 1.0) = 0.0;
uniform float turn_speed = 0.18;
uniform float brightness = 0.9;
uniform float game_time = 0.0;
uniform float flicker = 1.0;

void fragment() {
	float round_at = fract(UV.x + game_time * turn_speed);
	float half_at = fract(round_at * 2.0);
	// Each half is hottest at its head and thins out behind it.
	float chase = mix(0.35, 1.0, half_at * half_at);
	vec3 tint = mix(first_color.rgb, second_color.rgb, smoothstep(0.47, 0.53, round_at) * (1.0 - smoothstep(0.97, 1.0, round_at)));
	float lick = texture(matter, vec2(UV.x * 5.0, UV.y * 0.6 - game_time * 0.7)).r;
	float outer = clamp((UV.y - 0.42) / 0.58, 0.0, 1.0);
	float flame = smoothstep(outer, outer + 0.25, lick * chase * 1.1) * step(0.42, UV.y);
	float line = exp(-pow((UV.y - 0.42) / 0.035, 2.0));
	float runes = texture(marks, vec2(UV.x * 2.0 - game_time * 0.05, 0.5 * clamp((UV.y - 0.02) / 0.32, 0.0, 1.0))).b * step(UV.y, 0.34);
	vec3 color = tint * (flame * 0.9 + line * (0.6 + 0.8 * chase) + runes * 0.75) + core_color.rgb * line * chase * chase * 0.6 * mix(0.4, 1.0, flicker);
	ALBEDO = clamp(color * show * brightness, vec3(0.0), vec3(3.0));
}
