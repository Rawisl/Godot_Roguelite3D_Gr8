shader_type spatial;
// The souls of Soul Lantern, one multimesh of quads that always face the camera. Each instance sets, in its
// custom data, x: how far through its flight or drift it is (0 to 1), y: a seed, z: 0 while it flies into the
// lantern and 1 once it drifts up into the sky. A soul is a soft round light with a hot core, a thin cross
// glint and, while flying, a gentle shimmer. The instance colour tints it and its alpha dims it; added to
// what is behind.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 glow_color : source_color = vec4(0.36, 0.95, 0.78, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float brightness = 1.0;
uniform float game_time = 0.0;
// 1 lets the souls shimmer, 0 keeps them still (Reduce flashing).
uniform float flicker = 1.0;

varying vec4 v_custom;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 centre_world = MODEL_MATRIX[3].xyz;
	v_custom = INSTANCE_CUSTOM;
	vec4 centre = VIEW_MATRIX * vec4(centre_world, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xyz + vec3(VERTEX.xy * scale.xy, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float life = clamp(v_custom.x, 0.0, 1.0);
	float seed = v_custom.y;
	float drifting = v_custom.z;
	float shimmer = 1.0 + 0.25 * sin(game_time * 14.0 + seed * TAU) * flicker;
	float halo = exp(-r * r * 5.0);
	float core = exp(-r * r * 22.0);
	float glint = (exp(-abs(p.x) * 26.0) * exp(-abs(p.y) * 3.5) + exp(-abs(p.y) * 26.0) * exp(-abs(p.x) * 3.5)) * 0.55;
	// A drifting soul thins out as it rises; a flying one gets brighter as it nears the lantern.
	float fade = mix(0.55 + 0.45 * life, 1.0 - life * life, drifting);
	vec3 colour = glow_color.rgb * (halo * 0.9 + glint) + core_color.rgb * core * 1.1;
	ALBEDO = clamp(colour * fade * shimmer * brightness * COLOR.a, vec3(0.0), vec3(3.0));
	ALPHA = 1.0;
}
