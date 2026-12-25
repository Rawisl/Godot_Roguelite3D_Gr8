shader_type spatial;
// Hide of the Black Dragon: the colours painted on its corners, broken up by scales and stains that catch the light, and
// a violet light along its edges that is uneven as the hide is. The skin of its wings is thinner: veins in it, less rim.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
// Scales to the texture's own metre, and how deep they are cut.
uniform float scale_size = 3.2;
uniform float relief : hint_range(0.0, 3.0) = 1.0;
uniform float shine : hint_range(0.0, 1.0) = 0.4;

group_uniforms rim;
uniform vec4 rim_color : source_color = vec4(0.72, 0.28, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 4.0) = 2.0;
uniform float rim_width : hint_range(0.0, 1.0) = 0.6;
uniform float rim_below : hint_range(0.0, 1.0) = 0.25;
// Share of the rim that is left on the skin of the wings.
uniform float rim_on_wings : hint_range(0.0, 1.0) = 0.4;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	// Bone and claw are pale, the skin of a wing is red against everything else.
	float wing = smoothstep(0.012, 0.045, COLOR.r - COLOR.b);
	float pale = smoothstep(0.25, 0.5, COLOR.g);
	float stain = texture(noise_map, UV * 1.3).r;
	float scales = texture(noise_map, UV * scale_size).b;
	float grain = texture(noise_map, UV * scale_size * 1.7).a;
	float vein = texture(noise_map, UV * vec2(3.1, 1.3)).g;
	float height = mix(mix(scales * 0.7 + grain * 0.3, vein * 0.8 + grain * 0.2, wing), grain, pale);
	// The surface leans by how the height changes on the screen.
	vec3 across = dFdx(VERTEX);
	vec3 down = dFdy(VERTEX);
	vec3 r1 = cross(down, NORMAL);
	vec3 r2 = cross(NORMAL, across);
	float area = dot(across, r1);
	vec3 slope = sign(area) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(area) * NORMAL - slope * 0.05 * relief);
	vec3 skin = albedo_color.rgb * COLOR.rgb * texture(albedo_texture, UV).rgb;
	skin *= mix(mix(0.62, 1.28, scales * 0.55 + stain * 0.45), mix(0.7, 1.35, stain) * (1.0 - vein * 0.26), wing);
	ALBEDO = mix(skin, albedo_color.rgb * COLOR.rgb * mix(0.72, 1.08, grain), pale);
	METALLIC = 0.0;
	SPECULAR = shine;
	ROUGHNESS = mix(mix(0.5, 0.85, scales), 0.42, pale);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float rim = smoothstep(1.0 - rim_width, 1.0, edge) * mix(rim_below, 1.0, smoothstep(-0.4, 0.5, up));
	EMISSION = rim_color.rgb * rim * rim_strength * mix(0.6, 1.15, stain) * mix(1.0, rim_on_wings * (0.6 + vein * 0.9), wing);
}
