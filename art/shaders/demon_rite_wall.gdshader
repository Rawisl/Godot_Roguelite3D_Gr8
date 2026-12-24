shader_type spatial;
// A low round wall of energy (demon_mark.gd): it runs out from the middle, or stands round an altar, and is gone by the
// end of its time.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.25, 0.82, 0.66, 1.0);
// Set by the script.
uniform float share = 0.0;
uniform float fade = 1.0;
// Share of its reach it starts at: 1 for a wall that stands.
uniform float grow_from : hint_range(0.0, 1.0) = 0.15;
uniform float strength : hint_range(0.0, 1.0) = 0.75;
// Shards along its upper edge.
uniform float shards = 26.0;

void vertex() {
	float left = 1.0 - share;
	VERTEX.xz *= mix(grow_from, 1.0, 1.0 - left * left);
}

void fragment() {
	// 0 at the foot to 1 at the top.
	float up = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);
	float cell = UV.x * shards;
	float tall = mix(0.45, 1.0, fract(sin(floor(cell) * 91.7) * 437.5));
	float top = tall * (1.0 - abs(fract(cell) - 0.5) * 1.1);
	float body = 1.0 - smoothstep(top * 0.7, top, up);
	float foot = 1.0 - smoothstep(0.0, 0.25, up);
	ALBEDO = mix(glow_color.rgb, core_color.rgb, foot * 0.8);
	ALPHA = body * mix(0.35, 1.0, foot) * strength * (1.0 - share * share) * fade;
}
