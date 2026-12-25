// The fire of the Black Dragon, shared by everything of it that burns: soft, torn by noise, lit from inside. A part of
// a flame that is hot adds light, one that has cooled covers what is behind it, so it needs blend_premul_alpha.

uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.6, 0.22, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.02, 0.13, 1.0);
uniform vec4 bright_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);

// Colour of a place that is so hot, 0 to 1. heat: 0 violet all through, 1 orange at its hottest.
vec3 dragon_heat(float hot, float heat) {
	vec3 color = mix(ink_color.rgb, glow_color.rgb, smoothstep(0.02, 0.34, hot));
	color = mix(color, bright_color.rgb, smoothstep(0.34, 0.66, hot));
	return mix(color, mix(bright_color.rgb * 0.85 + 0.15, core_color.rgb, heat), smoothstep(0.62, 0.95, hot));
}

// p: x -1 to 1 across a flame, y 0 at its root to 1 at its tip. life 0 to 1 tears it up. Alpha is how much it covers.
vec4 dragon_fire(vec2 p, float life, float heat, float chance, float clock) {
	float slow = texture(noise_map, vec2(p.x * 0.2 + chance * 5.1, p.y * 0.4 - clock * 0.5 + chance * 3.7)).r;
	float fast = texture(noise_map, vec2(p.x * 0.45 - chance * 2.3, p.y * 0.8 - clock * 1.15 + chance)).a;
	float x = p.x + (slow - 0.5) * 1.2 * p.y;
	float wide = sin(3.1416 * pow(clamp(p.y, 0.0, 1.0), 0.6)) * 0.92 + 0.02;
	float body = 1.0 - abs(x) / max(wide, 0.04);
	float dense = body * 1.2 - fast * mix(0.32, 1.0, life) - smoothstep(0.5, 1.0, p.y) * 0.4;
	float shown = smoothstep(0.0, 0.55, dense) * smoothstep(0.0, 0.12, p.y);
	float hot = clamp(dense * 1.05 + (slow - 0.5) * 0.7 - p.y * 0.5 - life * 0.4 + 0.17 + heat * 0.24, 0.0, 1.0);
	float light = smoothstep(0.15, 0.7, hot);
	return vec4(dragon_heat(hot, heat) * shown * mix(0.7, 1.0, light), shown * mix(0.8, 0.62, light));
}
