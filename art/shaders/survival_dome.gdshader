shader_type spatial;
// Dome over the Fortress quarter in the survival challenge, drawn on a hemisphere mesh standing on the
// floor. It is clear at the top and melts away going down: the middle is a faint haze and the foot is
// gone, so it never walls off the arena. Rim light where the shell is seen edge-on, slow bands rising
// to the top. Both sides drawn, no depth write.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

// Palette `survival_dome`; the challenge sets them from its config.
uniform vec4 rim_color : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform vec4 fill_color : source_color = vec4(0.25, 0.55, 0.9, 1.0);
uniform vec4 band_color : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float fill_alpha = 0.14;
uniform float rim_power = 2.2;
uniform float rim_alpha = 0.9;
uniform float band_count = 5.0;
uniform float band_width = 0.2;
uniform float band_speed = 0.5;
uniform float band_alpha = 0.3;
// Height of the shell as a share of its top (0 floor, 1 top): gone below fade_bottom, fully clear from
// fade_top up. fade_curve above 1 keeps the middle fainter.
uniform float fade_bottom = 0.04;
uniform float fade_top = 0.8;
uniform float fade_curve = 1.8;
uniform float brightness = 1.3;
uniform float fade = 1.0;
uniform float game_time = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float rim = pow(1.0 - facing, rim_power) * rim_alpha;
	float h = clamp(local_pos.y / max(length(local_pos), 0.001), 0.0, 1.0);
	float b = fract(h * band_count - game_time * band_speed);
	float band = smoothstep(0.0, band_width * 0.5, b) * (1.0 - smoothstep(band_width * 0.5, band_width, b)) * band_alpha;
	float visible = pow(smoothstep(fade_bottom, fade_top, h), fade_curve);
	vec4 acc = vec4(fill_color.rgb * fill_alpha, fill_alpha);
	acc += vec4(band_color.rgb * band, band);
	acc += vec4(rim_color.rgb * rim, rim);
	acc *= fade * visible;
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
