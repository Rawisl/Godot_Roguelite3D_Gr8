shader_type canvas_item;
render_mode unshaded;

uniform float ink_strength : hint_range(0.0, 1.0) = 0.92;
uniform float ink_width : hint_range(0.5, 3.0, 0.05) = 1.15;
uniform float dot_strength : hint_range(0.0, 1.0) = 0.38;

void fragment() {
	// The picture comes and goes with the comic (ScreenManager._show_opening).
	float shown = COLOR.a;
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x, 0.0) * ink_width;
	vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y) * ink_width;
	vec3 c = texture(TEXTURE, UV).rgb;
	vec3 gx = texture(TEXTURE, UV + dx).rgb - texture(TEXTURE, UV - dx).rgb;
	vec3 gy = texture(TEXTURE, UV + dy).rgb - texture(TEXTURE, UV - dy).rgb;
	float edge = smoothstep(0.29, 0.72, sqrt(dot(gx, gx) + dot(gy, gy)));
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	float tone = floor(luma * 7.0 + 0.5) / 7.0;
	vec3 color = (c - luma) * 1.14 + mix(luma, tone, 0.62);
	color = (color - 0.5) * 1.14 + 0.5;
	vec3 ink = vec3(0.035, 0.055, 0.10);
	color = mix(ink, vec3(1.0, 0.949, 0.82), clamp(color, 0.0, 1.0));
	vec2 cell = fract(mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866)) * FRAGCOORD.xy / 5.0) - 0.5;
	float radius = 0.44 * (1.0 - smoothstep(0.05, 0.83, luma));
	float dots = 1.0 - smoothstep(radius - 0.08, radius + 0.08, length(cell));
	color = mix(color, ink, dots * dot_strength);
	COLOR = vec4(mix(color, ink, edge * ink_strength), shown);
}
