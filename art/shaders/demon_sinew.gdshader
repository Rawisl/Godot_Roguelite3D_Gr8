shader_type spatial;
// Skin and bone of the dark point's own demons: the colours painted on the vertices, hollows and all, times the grain of
// what a face is. One picture holds both grains, skin in red and bone in green; the alpha of a vertex says which it
// wears. The grain is felt as well as seen. A thin violet light runs along the edge of the body.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain_texture : source_color, filter_linear_mipmap, repeat_enable;
// Tints or darkens the whole race.
uniform vec4 albedo_color : source_color = vec4(1.0);
// Metres the grain stands up from the darkest to the palest of it. 0 for a flat picture.
uniform float grain_depth : hint_range(0.0, 0.05) = 0.012;

group_uniforms rim;
uniform vec4 rim_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
// 0 for none.
uniform float rim_strength : hint_range(0.0, 4.0) = 1.1;
// How far it reaches in from the edge: 0 hardly at all, 1 over the whole body.
uniform float rim_width : hint_range(0.0, 1.0) = 0.32;
// Share of it that is left on faces turned to the ground.
uniform float rim_below : hint_range(0.0, 1.0) = 0.1;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	vec2 grains = texture(grain_texture, UV).rg;
	float grain = mix(grains.r, grains.g, COLOR.a);
	ALBEDO = albedo_color.rgb * COLOR.rgb * grain;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	// The rim keeps to the shape of the body, not to the grain on it.
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float rim = smoothstep(1.0 - rim_width, 1.0, edge) * mix(rim_below, 1.0, smoothstep(-0.4, 0.5, up));
	EMISSION = rim_color.rgb * rim * rim_strength;
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 side_a = cross(down, NORMAL);
	vec3 side_b = cross(NORMAL, across);
	float area = dot(across, side_a);
	vec3 slope = sign(area) * (dFdx(grain) * side_a + dFdy(grain) * side_b);
	NORMAL = normalize(abs(area) * NORMAL - grain_depth * slope);
}
