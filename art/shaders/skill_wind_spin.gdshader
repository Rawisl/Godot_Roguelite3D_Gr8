shader_type spatial;
// A pinwheel of wind: a few long curved arms sweep out from a small ring round the runner to the
// edge of the skill's reach, turning like fan blades. Each arm is a bright thin line, and behind it
// it leaves a fading slash, as a whirlwind does. Drawn from a formula on a flat square whose half
// size is the reach. game_time turns it, so it holds on Pause; fade brings it in and out, and boost
// lights it up for a moment (a pulse of the skill).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.92, 1.0, 0.95, 1.0);
uniform vec4 glow_color : source_color = vec4(0.5, 0.9, 0.75, 1.0);
uniform float blade_count = 5.0;
// Turns per second.
uniform float spin_speed = 1.2;
// How far an arm bends back from the centre to the edge, in turns.
uniform float curve = 0.3;
// Length of the slash behind an arm, as a share of the gap to the next arm.
uniform float streak_length = 0.7;
// The small ring round the runner and the radius the arms start from, in the square's half size.
uniform float hub_radius = 0.1;
// How soft the arms and the slash are: width of an arm at the centre and its growth to the edge, and
// the overall brightness.
uniform float arm_width = 0.09;
uniform float arm_spread = 0.12;
uniform float intensity = 0.7;
uniform float game_time = 0.0;
uniform float boost = 0.0;
uniform float fade = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float turns = atan(p.y, p.x) / 6.2831853;
	// 0 on an arm, growing behind it up to 1 at the next arm.
	float behind = fract(game_time * spin_speed * blade_count - turns * blade_count - r * curve * blade_count);
	// Soft arm: a bell round the line, so it has no hard edge and does not break up into bands.
	float width = arm_width + arm_spread * r;
	float gap = min(behind, 1.0 - behind);
	float arm = exp(-pow(gap / width, 2.0));
	// The slash eases out behind the arm and is gone before the next arm.
	float slash = pow(1.0 - smoothstep(0.0, streak_length, behind), 2.0) * 0.45;
	float reach = smoothstep(hub_radius, hub_radius + 0.25, r) * (1.0 - smoothstep(0.55, 1.0, r));
	float hub = exp(-pow((r - hub_radius) / 0.03, 2.0));
	float a = ((arm * 0.8 + slash) * reach + hub * 0.5) * intensity * fade * (1.0 + boost * 0.8);
	ALBEDO = mix(glow_color.rgb, core_color.rgb, clamp(arm + hub, 0.0, 1.0)) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
