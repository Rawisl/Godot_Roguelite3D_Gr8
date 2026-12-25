shader_type spatial;
// The stone of a meteor of the Black Dragon: black slag that has split, with heat in the splits and at its front.
render_mode unshaded, shadows_disabled, fog_disabled;

uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.6, 0.22, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform vec4 slag_color : source_color = vec4(0.1, 0.05, 0.12, 1.0);

varying vec3 on;

void vertex() {
	on = VERTEX;
	// Not a ball.
	VERTEX *= 0.86 + 0.3 * textureLod(noise_map, on.xy * 0.4 + on.z * 0.27, 2.0).r;
}

void fragment() {
	vec2 spot = vec2(atan(on.x, on.z) * 0.16, on.y * 0.45);
	float crack = texture(noise_map, spot * 1.6).g;
	float lump = texture(noise_map, spot * 2.2 + 0.3).r;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float hot = clamp(crack * 1.5 + (lump - 0.55) * 0.9, 0.0, 1.0);
	vec3 slag = slag_color.rgb * mix(0.4, 1.6, lump);
	vec3 heat = mix(glow_color.rgb * 1.2, core_color.rgb * 1.3, smoothstep(0.35, 0.8, hot));
	ALBEDO = mix(slag, heat, smoothstep(0.18, 0.5, hot)) + glow_color.rgb * pow(1.0 - facing, 2.0) * 1.2;
}
