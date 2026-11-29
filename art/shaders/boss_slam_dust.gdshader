shader_type spatial;
// Bulwark slam dust puff: one soft round smoke puff per CPUParticles3D particle. Colour and alpha come only
// from the particle COLOR (colour ramp), the quad billboards toward the camera, and the edge fades to zero
// with a slightly lumpy outline. No instance uniforms, so the material is shared and never changes at runtime.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

// Radius (0..1 of the quad half-size) where the puff starts to fall off.
uniform float core_radius = 0.0;
uniform float edge_lump = 0.07;

varying float v_seed;

void vertex() {
	v_seed = INSTANCE_CUSTOM.z;
	// Camera-facing particle billboard that keeps the particle scale and rotates by its random angle.
	mat4 mat_world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	mat_world = mat_world * mat4(
		vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0),
		vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float ang = atan(d.y, d.x);
	float ph = v_seed * TAU;
	float lump = 1.0 + edge_lump * sin(ang * 3.0 + ph) + edge_lump * 0.7 * sin(ang * 5.0 - ph * 1.7);
	float m = 1.0 - smoothstep(core_radius, 1.0, length(d) / lump);

	float a = clamp(COLOR.a * m, 0.0, 1.0);
	ALBEDO = COLOR.rgb * a;
	ALPHA = a;
}
