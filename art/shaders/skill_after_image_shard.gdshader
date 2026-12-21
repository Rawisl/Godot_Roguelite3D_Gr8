shader_type spatial;
// A shard of an After Image breaking like glass: one flat triangle, drawn from one MultiMesh (INSTANCE_CUSTOM.x is how
// far through its life the shard is, 0 to 1). The body is jade-blue, the three edges are white, and it fades out
// over the second half of its life. `flicker` 0 (Reduce flashing) dims the white edge.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

uniform vec4 jade_color : source_color = vec4(0.2, 0.82, 0.78, 1.0);
uniform vec4 indigo_color : source_color = vec4(0.1, 0.12, 0.45, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flicker = 1.0;

varying float v_life;

void vertex() {
	v_life = INSTANCE_CUSTOM.x;
}

void fragment() {
	float a = UV.x;
	float b = UV.y;
	float c = 1.0 - a - b;
	float edge = 1.0 - smoothstep(0.0, 0.18, min(a, min(b, c)));
	vec3 body = mix(indigo_color.rgb, jade_color.rgb, 0.6 + 0.4 * a);
	vec3 col = mix(body, core_color.rgb, edge * mix(0.5, 1.0, flicker));
	float alpha = 0.85 * (1.0 - smoothstep(0.5, 1.0, v_life));
	ALBEDO = col * alpha;
	ALPHA = alpha;
}
