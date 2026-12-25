shader_type spatial;
// Air pushed out by a heavy blow, seen through: a band with hard facets that thins out as it runs (BroodRibbon.veil()).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.97, 0.89, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.71, 0.21, 1.0, 1.0);
uniform float veil : hint_range(0.0, 1.0) = 0.42;
uniform float share = 1.0;
uniform float apart = 0.0;
uniform float clock = 0.0;

varying float chance;

void vertex() {
	chance = UV2.x;
}

void fragment() {
	float ends = smoothstep(0.0, 0.15, UV.x) * (1.0 - smoothstep(0.85, 1.0, UV.x));
	float body = 1.0 - UV.y;
	ALBEDO = mix(glow_color.rgb, core_color.rgb, body * 0.6 + chance * 0.25);
	ALPHA = veil * body * (0.55 + 0.45 * chance) * ends * (1.0 - apart) * step(UV.x, share);
}
