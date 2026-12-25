shader_type spatial;
// A wave of force over the ground (UmbraWave) on the ring of AbyssShapes.shock(): torn threads that lean outward and are
// eaten away as they run. UV.x round it, UV.y 0 at its foot to 1 at its crest.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(0.86, 0.74, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 ink_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
// Set by the script: 0 to 1 over its run, a number of its own, and how many times the texture goes round it.
uniform float share = 0.0;
uniform float seed = 0.0;
uniform float turns = 5.0;

void vertex() {
	float lump = textureLod(smoke_tex, vec2(UV.x * turns * 0.5 + seed, seed), 0.0).r;
	VERTEX.xz = mix(VERTEX.xz, normalize(VERTEX.xz) * 0.97, share * 0.35);
	// Low as it begins, and never of one height.
	VERTEX.y *= (0.3 + 0.9 * lump) * smoothstep(0.0, 0.45, share + 0.12);
}

void fragment() {
	float thread = texture(smoke_tex, vec2(UV.x * turns + seed, UV.y * 0.35 - share * 0.5)).g;
	float lump = texture(smoke_tex, vec2(UV.x * turns * 0.6 - seed, UV.y * 0.4 - share * 0.25)).r;
	float mass = UV.y * 0.55 + (thread - 0.45) * 0.8 + (lump - 0.45) * 1.0;
	float gone = mix(0.05, 1.05, share);
	float left = mass - gone * 0.8;
	float body = smoothstep(0.0, 0.4, left);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, smoothstep(0.35, 1.0, thread * 0.75 + UV.y * 0.3));
	color = mix(color, core_color.rgb, smoothstep(0.75, 1.1, thread * UV.y * 1.3) * (1.0 - share));
	ALBEDO = color;
	ALPHA = body * smoothstep(0.0, 0.35, UV.y) * (1.0 - share * share) * 0.7;
}
