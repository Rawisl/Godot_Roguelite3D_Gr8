shader_type spatial;
// Fire the Chained Dragon gathers in its jaws or its irons (DemonCharge): a boiling heart that wells over, light round it, wisps
// drawn in from all sides. No edge anywhere. Faces the camera.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
// Set by the script.
uniform float share = 0.0;
uniform float spin = 0.0;
uniform float fade = 1.0;
// Metres it is drawn toward the camera, so the body it hangs on does not hide it.
uniform float toward_camera = 0.55;

void vertex() {
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	middle.xyz -= normalize(middle.xyz) * toward_camera;
	POSITION = PROJECTION_MATRIX * vec4(middle.xyz + vec3(VERTEX.xy * 1.35, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x) / 6.2831853;
	float boil = texture(noise_texture, p * 0.35 + vec2(spin * 0.11, -spin * 0.17)).g * 0.6 + texture(noise_texture, p * 0.8 - vec2(spin * 0.2, spin * 0.1)).r * 0.4;
	float size = mix(0.08, 0.36, share);
	float heart = smoothstep(0.0, 1.0, (size * (0.65 + boil * 0.8) - r) / size * 1.6);
	float halo = exp(-r * r / (size * size) * 0.9) * 0.55 * (1.0 - smoothstep(0.75, 1.0, r));
	// Wisps wind in, faster toward the end.
	float wisp = texture(noise_texture, vec2(r * 0.45 + spin * 0.55, turn * 3.0 + r * 0.35)).b;
	float drawn = smoothstep(0.72, 1.0, wisp) * (1.0 - smoothstep(0.6, 1.0, r)) * smoothstep(size * 0.8, size * 1.8, r) * mix(0.35, 1.0, share);
	float beat = 0.88 + 0.12 * sin(spin * 9.0);
	vec3 color = glow_color.rgb * (heart * mix(0.6, 1.15, boil) + halo + drawn) + core_color.rgb * pow(heart, 3.0) * boil * 0.75;
	ALBEDO = color * beat * fade;
	ALPHA = clamp(heart + halo + drawn, 0.0, 1.0) * fade;
}
