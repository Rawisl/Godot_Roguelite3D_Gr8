shader_type spatial;
// The turns of the blood chain round the commander (BloodChain): thin strands that wind up an open cylinder.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.74, 1.0);
uniform vec4 glow_color : source_color = vec4(0.78, 0.06, 0.16, 1.0);
uniform float turns = 2.0;
uniform float strand_width : hint_range(0.02, 0.5) = 0.17;
// Set per mesh: how far it has wound, and 1 at a pull down to 0.
uniform float flow = 0.0;
uniform float flash = 0.0;

void fragment() {
	float off = abs(fract(UV.y * turns + UV.x - flow) - 0.5);
	float wide = strand_width * (1.0 + flash);
	float strand = 1.0 - smoothstep(wide * 0.7, wide, off);
	float hot = 1.0 - smoothstep(0.0, wide * 0.6, off);
	ALBEDO = mix(glow_color.rgb, core_color.rgb, hot * mix(0.35, 1.0, flash));
	ALPHA = strand;
}
