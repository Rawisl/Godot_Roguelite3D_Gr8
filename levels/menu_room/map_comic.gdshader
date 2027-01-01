shader_type canvas_item;
render_mode unshaded;

// The same capture prints as ink on bare paper, then fills with its own colors.
uniform float color_amount : hint_range(0.0, 1.0) = 0.0;

// 0: not open yet, the whole picture in one dark brown with its lines still to be made out. 1: open.
// In between a glowing line wipes the brown away, from the foot up.
uniform float opened : hint_range(0.0, 1.0) = 1.0;

varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x, 0.0) * 2.8;
	vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y) * 2.8;
	vec4 c = texture(TEXTURE, UV);
	vec4 gx = texture(TEXTURE, UV + dx) - texture(TEXTURE, UV - dx);
	vec4 gy = texture(TEXTURE, UV + dy) - texture(TEXTURE, UV - dy);
	float edge = smoothstep(0.13, 0.50, sqrt(dot(gx, gx) + dot(gy, gy)));
	float light = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec2 cell = fract(mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866)) * FRAGCOORD.xy / 4.0) - 0.5;
	float radius = 0.42 * (1.0 - smoothstep(0.04, 0.7, light));
	float dots = 1.0 - smoothstep(radius - 0.09, radius + 0.09, length(cell));
	vec3 ink = vec3(0.065, 0.045, 0.035);
	float print_alpha = max(edge, max(1.0 - smoothstep(0.08, 0.18, light), dots * 0.86));
	float tone = floor(light * 6.0 + 0.5) / 6.0;
	vec3 color = (c.rgb - light) * 1.35 + mix(light, tone, 0.65) * 1.18 + 0.035;
	color = mix(clamp(color, 0.0, 1.0), ink, max(edge * 0.78, dots * 0.25));
	float alpha = mix(print_alpha, 1.0, color_amount);
	float outline = max(abs(gx.a), abs(gy.a));
	COLOR = vec4(mix(ink, color, color_amount * c.a), max(outline, alpha * c.a) * opacity);
	if (opened < 1.0) {
		float shade = floor(pow(light, 0.6) * 5.0 + 0.5) / 5.0;
		vec3 dim = mix(vec3(0.23, 0.15, 0.10), vec3(0.60, 0.44, 0.30), shade);
		vec4 closed = vec4(mix(dim, vec3(0.07, 0.042, 0.03), edge * 0.85), max(outline, c.a) * opacity);
		float height = 1.0 - UV.y + 0.03 * sin(UV.x * 21.0) + 0.02 * sin(UV.x * 47.0);
		float line = mix(-0.15, 1.15, smoothstep(0.2, 0.95, opened));
		COLOR = mix(COLOR, closed, smoothstep(line - 0.02, line + 0.02, height));
		float glow = exp(-abs(height - line) * 26.0) * c.a * opacity;
		COLOR = vec4(mix(COLOR.rgb, vec3(1.0, 0.80, 0.36), glow), max(COLOR.a, glow));
	}
}
