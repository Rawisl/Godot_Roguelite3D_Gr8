shader_type spatial;
// A false Demon Lord: its flesh with holes of nothing in it, so that the ground shows through, and a violet edge that
// trembles. Colours are painted on the vertices, as in demon_flesh.
render_mode cull_back, diffuse_burley, specular_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(0.62, 0.55, 0.85, 1.0);
uniform vec4 rim_color : source_color = vec4(0.72, 0.55, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 4.0) = 1.0;
// Share of its body that is there.
uniform float solid : hint_range(0.0, 1.0) = 0.68;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	// An even screen of dots, 4 by 4.
	ivec2 cell = ivec2(FRAGCOORD.xy) % 4;
	int order = (cell.x ^ cell.y) * 4 + cell.y;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.55, 1.0, edge);
	if (float((order * 7) % 16) / 16.0 > solid + rim) {
		discard;
	}
	ALBEDO = albedo_color.rgb * COLOR.rgb * texture(albedo_texture, UV).rgb;
	ROUGHNESS = 1.0;
	EMISSION = rim_color.rgb * rim * rim_strength * (0.8 + 0.2 * sin(TIME * 17.0 + FRAGCOORD.y * 0.12));
}
