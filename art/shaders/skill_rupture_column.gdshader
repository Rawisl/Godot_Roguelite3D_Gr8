shader_type spatial;
// The column of energy of Celestial Rupture, on an open cylinder (no caps) standing on the ground: streaks run
// down it, it is brightest at the foot and thins out toward the top, and its rim glows. intensity sets its
// strength (above 1 it burns white for the impact frames), fade takes it out; height is the cylinder's height
// in metres. game_time moves the streaks, so they hold on Pause.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.76, 0.3, 1.0);
uniform float height = 24.0;
uniform float streak_count = 14.0;
uniform float streak_speed = 2.2;
uniform float intensity = 1.0;
uniform float fade = 1.0;
uniform float game_time = 0.0;

varying float ht;

void vertex() {
	ht = VERTEX.y / height + 0.5;
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float rim = pow(1.0 - facing, 1.6);
	float streaks = 0.6 + 0.4 * sin(UV.x * streak_count * 6.2831853 + ht * 14.0 - game_time * streak_speed * 6.2831853);
	float k = intensity * fade * mix(1.0, 0.3, pow(ht, 0.8)) * streaks * (0.35 + 0.65 * rim + 0.2);
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(rim * 0.6 + (intensity - 1.0) * 0.5, 0.0, 1.0)) * k;
	ALPHA = clamp(k, 0.0, 1.0);
}
