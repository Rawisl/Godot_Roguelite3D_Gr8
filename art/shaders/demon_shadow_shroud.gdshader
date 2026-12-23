shader_type spatial;
// Shadow that clings to whoever the Shadow Dragon holds (shadow_shroud.gd): a low haze round the body and two bright
// bands that cross and turn, so it reads as a bond and not as smoke of the place. Drawn on an open cylinder.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.01, 0.05, 1.0);
// Set by the script.
uniform float height = 1.9;
uniform float spin = 0.0;
uniform float fade = 1.0;
// Metres a band is wide, and how far it sways up and down as a share of the height.
uniform float band_width = 0.12;
uniform float band_sway : hint_range(0.0, 0.5) = 0.2;
uniform float haze_alpha : hint_range(0.0, 1.0) = 0.42;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float band(float up, float middle) {
	float gap = abs(up - middle) * height;
	return 1.0 - smoothstep(band_width * 0.35, band_width * 0.5, gap);
}

void fragment() {
	float up = at.y / height + 0.5;
	float round_it = atan(at.x, at.z);
	float smoke = 0.5 + 0.25 * sin(round_it * 3.0 + spin * 1.3) + 0.25 * sin(round_it * 5.0 - spin * 0.9);
	float haze = smoothstep(0.0, 0.4, smoke * 1.2 - up) * haze_alpha;
	float bond = max(band(up, 0.5 + band_sway * sin(round_it + spin)), band(up, 0.5 - band_sway * sin(round_it + spin)));
	vec3 color = mix(ink_color.rgb, glow_color.rgb, 0.35 * up);
	ALBEDO = mix(color, mix(glow_color.rgb, core_color.rgb, 0.35), bond);
	ALPHA = max(haze, bond * 0.9) * fade;
}
