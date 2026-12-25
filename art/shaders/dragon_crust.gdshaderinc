// Ground the Black Dragon's fire has eaten into, shared by its pools and its trail: a burnt crust with light down in its
// cracks, an edge that is torn and still burning, no drawn line anywhere.

uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 rim_color : source_color = vec4(0.72, 0.34, 1.0, 1.0);
uniform vec4 fire_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
uniform vec4 fill_color : source_color = vec4(0.13, 0.03, 0.18, 1.0);
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.86;
// Metres the burning edge reaches in, and metres it is torn by.
uniform float rim_width = 0.75;
uniform float torn = 0.7;

// place: metres on the ground. depth: metres in from the outline. heat: 1 burning to 0 cold. view: way to the eye.
vec4 dragon_crust(vec2 place, float depth, float heat, float seconds, vec3 view) {
	float crust = texture(noise_map, place * 0.1).r;
	float fine = texture(noise_map, place * 0.27 + 0.37).a;
	float inside = depth - (fine * 0.55 + crust * 0.45) * torn;
	// The cracks lie a little lower than the crust: they shift against it as the eye moves.
	vec2 low = place - view.xz / max(view.y, 0.3) * 0.14 * crust;
	float crack = texture(noise_map, low * 0.13 + (crust - 0.5) * 0.09).g;
	float vein = texture(noise_map, low * 0.29 + 0.6).g;
	float beat = 0.62 + 0.38 * sin(seconds * 2.1 + crust * 14.0);
	float light = clamp(crack * 1.25 + vein * 0.4 - 0.12, 0.0, 1.0) * beat * heat;
	float edge = smoothstep(-0.05, 0.12, inside) * (1.0 - smoothstep(0.1, rim_width, inside));
	float ember = edge * (0.45 + 0.75 * texture(noise_map, place * 0.4 - seconds * vec2(0.03, 0.05)).a) * heat;
	vec3 color = mix(fill_color.rgb * 0.22, fill_color.rgb, crust * 0.7 + fine * 0.3);
	color += fire_color.rgb * light * 1.15 + rim_color.rgb * pow(light, 3.0) * 0.45;
	color += mix(fire_color.rgb, rim_color.rgb, smoothstep(0.45, 1.1, ember)) * ember * 1.05;
	return vec4(color, smoothstep(-0.05, 0.2, inside) * mix(fill_alpha, 1.0, max(ember, light)));
}
