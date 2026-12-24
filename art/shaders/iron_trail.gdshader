shader_type spatial;
// Air set alight by a chain or a spiked ball that cuts through it (DragonChains). UV.x is how old a place is, 0 at the iron to
// 1 where it ends; UV.y runs from the end of the iron inward. Mostly light: thin smoke is all that is solid in it.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
uniform float strength : hint_range(0.0, 2.0) = 0.85;

void fragment() {
	float left = 1.0 - UV.x;
	float streak = texture(noise_texture, vec2(UV.x * 0.55 - TIME * 0.9, UV.y * 0.9)).b;
	float wisp = texture(noise_texture, vec2(UV.x * 1.1 - TIME * 0.5, UV.y * 1.7 + 0.4)).g;
	// Brightest along the way of the hook, thinning to nothing inward.
	float band = exp(-pow((UV.y - 0.12) * 3.2, 2.0));
	float body = band * left * left * smoothstep(0.25, 0.95, streak * 0.75 + wisp * 0.45 + left * 0.25);
	ALBEDO = (glow_color.rgb * body * 1.5 + core_color.rgb * pow(body, 2.2) * 1.4) * strength;
	ALPHA = clamp(body * 1.6, 0.0, 1.0);
}
