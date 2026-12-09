shader_type canvas_item;
render_mode unshaded;

uniform bool comic = false;
uniform vec4 ink : source_color = vec4(0.19, 0.10, 0.10, 1.0);
uniform vec4 highlight : source_color = vec4(0.95, 0.74, 0.47, 1.0);

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float luminance(vec3 tone) {
	return dot(tone, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	float opacity = COLOR.a;
	float speckle = grain(floor(FRAGCOORD.xy)) - 0.5;
	if (comic) {
		vec2 step_size = TEXTURE_PIXEL_SIZE * 2.4;
		float light = luminance(texture(TEXTURE, UV).rgb);
		float edge_x = luminance(texture(TEXTURE, UV + vec2(step_size.x, 0.0)).rgb)
			- luminance(texture(TEXTURE, UV - vec2(step_size.x, 0.0)).rgb);
		float edge_y = luminance(texture(TEXTURE, UV + vec2(0.0, step_size.y)).rgb)
			- luminance(texture(TEXTURE, UV - vec2(0.0, step_size.y)).rgb);
		float outline = smoothstep(0.035, 0.22, length(vec2(edge_x, edge_y)));
		float tones = floor(smoothstep(0.08, 0.87, light) * 6.0) / 6.0;
		float hatch = step(0.78, fract((FRAGCOORD.x + FRAGCOORD.y) * 0.18));
		vec3 print_color = mix(ink.rgb, highlight.rgb, tones * (1.0 - outline * 0.85));
		COLOR = vec4(print_color * (1.0 - hatch * (1.0 - tones) * 0.21) + speckle * 0.04, opacity);
	} else {
		vec2 edge = abs(UV * 2.0 - 1.0);
		float patina = smoothstep(0.35, 1.0, max(edge.x, edge.y)) * 0.12;
		float fibers = sin(UV.x * 52.0 + sin(UV.y * 20.0)) * sin(UV.y * 76.0) * 0.005;
		vec3 paper = mix(vec3(0.993, 0.989, 0.978), vec3(0.80, 0.77, 0.72), patina);
		COLOR = vec4(paper + fibers + speckle * 0.021, opacity);
	}
}
