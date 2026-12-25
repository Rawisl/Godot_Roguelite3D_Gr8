shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The ground round a soul lamp without fire: a dashed ring where one stands to feed it, and faint waves that run in
// toward the lamp. `wanted` is how loud it calls; 0 is nothing.

uniform vec4 color : source_color = vec4(0.25, 0.81, 1.0, 1.0);
uniform float strength = 0.5;
// Waves a second; 0 holds them still.
uniform float pace = 0.35;
uniform float dashes = 16.0;
uniform float wanted : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU;
	float dash = smoothstep(0.3, 0.38, abs(fract(turn * dashes) - 0.5) + 0.12);
	float rim = (1.0 - smoothstep(0.012, 0.035, abs(r - 0.94))) * dash;
	float wave = fract(r * 1.6 + TIME * pace);
	float run = smoothstep(0.72, 0.94, wave) * (1.0 - smoothstep(0.94, 1.0, wave));
	run *= smoothstep(0.3, 0.5, r) * (1.0 - smoothstep(0.75, 0.92, r));
	ALBEDO = color.rgb * strength * wanted;
	ALPHA = clamp(rim + run * 0.55, 0.0, 1.0);
}
