shader_type spatial;
// The net the Demon Lord throws over the field for its last move (lord_ruin.gd): one ring for each circle that will
// burst, lit in the order they burst in. Red while it waits, white-hot just before, violet once it has burst, then out.
// INSTANCE_CUSTOM: x which layer it is of, 0 to 2, y a chance of its own.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.76, 0.86, 1.0);
uniform vec4 glow_color : source_color = vec4(0.66, 0.06, 0.3, 1.0);
uniform vec4 spent_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
#include "res://art/shaders/abyss_vapour.gdshaderinc"

uniform float line_width : hint_range(0.01, 0.2) = 0.05;
// Set by the script, one for each layer: how near its burst is, 0 to 1, and how long ago it was, 0 to 1.
uniform vec3 due = vec3(0.0);
uniform vec3 gone = vec3(0.0);
uniform float clock = 0.0;

varying flat float my_due;
varying flat float my_gone;
varying flat float chance;

void vertex() {
	int layer = int(INSTANCE_CUSTOM.x + 0.5);
	my_due = layer == 0 ? due.x : (layer == 1 ? due.y : due.z);
	my_gone = layer == 0 ? gone.x : (layer == 1 ? gone.y : gone.z);
	chance = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float wide = line_width * (1.0 + my_due);
	float ring = 1.0 - smoothstep(wide * 0.5, wide, abs(r - 0.94));
	// A second ring runs in from the first and is there as it bursts.
	ring = max(ring, (1.0 - smoothstep(wide * 0.3, wide * 0.7, abs(r - mix(0.94, 0.12, my_due)))) * 0.8 * step(0.01, my_due));
	// Spokes that join the net, turning slowly.
	float spoke = abs(fract((a + clock * 0.25 + chance * 6.28) / 6.2831853 * 6.0) - 0.5) * 2.0;
	float web = smoothstep(0.93, 0.97, spoke) * step(r, 0.94) * smoothstep(0.35, 0.6, r);
	float body = max(ring, web * 0.7);
	vec3 color = mix(glow_color.rgb, core_color.rgb, smoothstep(0.75, 1.0, my_due) * (1.0 - step(0.001, my_gone)));
	color = mix(color, spent_color.rgb, smoothstep(0.0, 0.15, my_gone));
	float fire = wisp(vec2(a / 6.2831853 * 2.0 + chance, r * 0.6 - clock * 0.35)) * 0.6 + billow(p * 0.35 + chance) * 0.4;
	// Once it has burst the ring is eaten away, not faded.
	body *= smoothstep(0.1, 0.45, fire + 0.35 * my_due * (1.0 - step(0.001, my_gone)) - my_gone * 1.1 + 0.05) * (0.45 + 0.65 * fire);
	float near = max(1.0 - abs(r - 0.9) * 5.0, 0.0);
	// The ground under it heats up from below as its turn comes.
	float under = my_due * my_due * smoothstep(0.45, 0.95, fire) * (1.0 - smoothstep(0.7, 0.95, r)) * 0.55;
	float seen = smoothstep(0.0, 0.12, my_due) * (1.0 - smoothstep(0.3, 1.0, my_gone));
	ALBEDO = (color * body + color * (near * near * 0.22 * fire + under)) * seen;
	ALPHA = clamp(body * 0.65 + under * 0.4, 0.0, 1.0) * seen;
}
