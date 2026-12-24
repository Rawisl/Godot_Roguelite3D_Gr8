shader_type spatial;
// Fire that shines through a part of the Brood Queen: a thin skin over her wings, thorns, claws, throat or the lip of her
// nest. UV.x is how far along the part a point is; it lights up from 0 on.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.97, 0.89, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.71, 0.21, 1.0, 1.0);
uniform float strength : hint_range(0.0, 3.0) = 0.95;
// Set by the script: how bright, how far along it is lit, seconds.
uniform float power = 0.0;
uniform float lit = 1.0;
uniform float clock = 0.0;

void fragment() {
	float gone = step(UV.x, lit * 1.02);
	// Brightest where the fire has just come to.
	float front = (1.0 - smoothstep(0.0, 0.22, lit - UV.x)) * step(lit, 0.999);
	float flicker = 0.8 + 0.2 * sin(clock * 13.0 + floor(UV.x * 22.0) * 2.1) * sin(clock * 7.0 + UV.x * 9.0);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 color = mix(glow_color.rgb, core_color.rgb, clamp(front + (1.0 - rim) * 0.25, 0.0, 1.0));
	ALBEDO = color * gone * power * strength * flicker * (0.45 + 0.55 * rim + front);
}
