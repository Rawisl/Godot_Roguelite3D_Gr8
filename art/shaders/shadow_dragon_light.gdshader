shader_type spatial;
// Light over parts of the Shadow Dragon: the edges of its wings, its spines, its claws, its throat. UV.x runs along the part;
// a brighter place wanders down it.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform float strength : hint_range(0.0, 4.0) = 1.1;
// Set by the script: 0 out to 1 full, and its own clock.
uniform float power = 0.0;
uniform float clock = 0.0;

void fragment() {
	float runs = pow(0.5 + 0.5 * sin(UV.x * 9.0 - clock * 5.0), 6.0);
	float lit = smoothstep(0.0, 0.35, power * 1.35 - UV.x * 0.35);
	vec3 color = mix(glow_color.rgb, core_color.rgb, runs * power);
	ALBEDO = color * strength * power * lit * (0.55 + 0.45 * runs);
}
