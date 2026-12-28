shader_type spatial;
// The beam: a dark red rod with a hot heart, its skin crawling away from the mouth.
render_mode unshaded, blend_premul_alpha, cull_back, shadows_disabled, depth_draw_always;
uniform sampler2D noise_map : repeat_enable;
uniform float fade = 1.0;
uniform float reach = 10.0;
uniform float hot = 0.0;
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grain = texture(noise_map, vec2(UV.x * 2.0, UV.y * reach * 0.16 + TIME * 4.0)).r;
	float core = smoothstep(0.72, 0.98, facing + (grain - 0.5) * 0.25);
	float body = smoothstep(0.1, 0.55, facing + (grain - 0.5) * 0.5);
	vec3 red = mix(vec3(0.06, 0.0, 0.004), vec3(0.24, 0.0, 0.006), body);
	red *= 1.0 + hot * 1.6;
	vec3 heart = mix(vec3(0.58, 0.03, 0.02), vec3(1.0, 0.1, 0.05), hot);
	float thread = smoothstep(0.9, 1.0, facing + (grain - 0.5) * 0.12) * hot;
	ALBEDO = (mix(red, heart, core) + vec3(0.1, 0.42, 0.3) * thread) * body * fade;
	ALPHA = body * fade * mix(0.7, 0.95, core);
	if (body < 0.2) {
		discard;  // it leaves its depth, so what hangs round it shows only in front of it
	}
}
