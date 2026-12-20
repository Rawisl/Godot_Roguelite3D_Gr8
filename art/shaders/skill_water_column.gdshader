shader_type spatial;
// A column of falling water, drawn from a formula on a tall cylinder: many soft strands with bright
// drops that run down them, foam where it meets the ground. The column grows down from the sky as
// reach goes 0 to 1. UV.x goes round the column, UV.y runs from the top (0) to the ground (1).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.88, 0.96, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.3, 0.62, 1.0, 1.0);
uniform float strand_count = 14.0;
// How fast the drops run down, in column heights per second.
uniform float fall_speed = 1.6;
// How thin the column starts (share of its full width) and how wide its foot spreads when it lands.
uniform float thin = 0.45;
uniform float foot_flare = 1.4;
// 0 to 1: the column swells to its full width as it comes down.
uniform float swell = 1.0;
// 0 to 1: the foot spreads out over the ground as the water lands.
uniform float spread = 0.0;
uniform float game_time = 0.0;
uniform float reach = 1.0;
uniform float fade = 1.0;

void vertex() {
	float v = UV.y;
	float width = mix(thin, 1.0, swell);
	float foot = pow(smoothstep(0.5, 1.0, v), 2.2) * foot_flare * spread;
	VERTEX.xz *= width + foot;
}

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	float v = UV.y;
	float cell = UV.x * strand_count;
	float id = floor(cell);
	float h = hash(id);
	float strand = smoothstep(0.5, 0.1, abs(fract(cell) - 0.5));
	float run = fract(v * (2.0 + h * 2.0) - game_time * fall_speed * (0.8 + h * 0.5) + h * 7.0);
	float drops = smoothstep(0.0, 0.15, run) * (1.0 - smoothstep(0.15, 0.85, run));
	float body = 0.3 + 0.7 * drops;
	float facing = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.5);
	float top = smoothstep(0.0, 0.1, v);
	float foam = smoothstep(0.8, 1.0, v);
	float revealed = step(v, reach);
	float a = (strand * body * facing * 0.8 + foam * 0.6) * top * revealed * fade;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(drops * strand + foam, 0.0, 1.0)) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
