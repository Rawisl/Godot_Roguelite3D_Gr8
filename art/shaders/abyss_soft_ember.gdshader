shader_type spatial;
// One spark in a soft look (AbyssSparks): a streak of light along its flight with a white heart and a halo, no body at all.
// Its Y is the way it flies; it is turned round that to face the camera.
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Length and width against the size of the particle.
uniform float reach = 1.5;
uniform float width = 0.42;
uniform float brightness : hint_range(0.0, 4.0) = 1.3;

void vertex() {
	vec3 up = MODEL_MATRIX[1].xyz;
	float big = length(up);
	up /= max(big, 0.0001);
	vec3 look = INV_VIEW_MATRIX[2].xyz;
	vec3 side = normalize(cross(up, look) + vec3(0.0001, 0.0, 0.0));
	vec3 at = MODEL_MATRIX[3].xyz + (up * VERTEX.y * reach + side * VERTEX.x * width) * big;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Its head is in front, a tail behind it.
	float along = -p.y;
	float taper = smoothstep(-1.0, 0.45, along) * (1.0 - smoothstep(0.55, 1.0, along));
	float off = abs(p.x);
	float halo = pow(max(1.0 - off, 0.0), 2.5) * taper;
	float heart = pow(max(1.0 - off * 2.6, 0.0), 1.5) * taper * taper;
	vec3 color = COLOR.rgb * halo * 0.75 + mix(COLOR.rgb, vec3(1.0), 0.35) * heart;
	ALBEDO = color * brightness * COLOR.a;
	ALPHA = heart * 0.7 * COLOR.a;
}
