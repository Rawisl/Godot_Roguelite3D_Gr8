shader_type spatial;
// Links of the Demon Lord's chains (LordLinks): dark iron, each link catching the light for an instant as a glint runs
// down the chain, so that it never glows from end to end.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 iron_color : source_color = vec4(0.2, 0.19, 0.25, 1.0);
uniform vec4 glow_color : source_color = vec4(0.66, 0.06, 0.3, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.76, 0.86, 1.0);
// Links from one glint to the next, and glints a second.
uniform float spacing = 13.0;
uniform float pace = 1.8;
// Heat every link keeps.
uniform float ember : hint_range(0.0, 1.0) = 0.12;
// Set by the script.
uniform float clock = 0.0;
// 1 toward the far end, -1 back toward the hand.
uniform float runs = 1.0;

varying flat float glint;

void vertex() {
	float turn = fract(float(INSTANCE_ID) / spacing - clock * pace * runs);
	glint = pow(1.0 - abs(turn - 0.5) * 2.0, 6.0);
}

void fragment() {
	ALBEDO = iron_color.rgb;
	ROUGHNESS = 0.55;
	METALLIC = 0.3;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = glow_color.rgb * (ember + rim * 0.35 + glint * 0.9) + core_color.rgb * glint * glint * 0.7;
}
