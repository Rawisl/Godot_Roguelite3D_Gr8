shader_type spatial;
// Scraps of shadow (UmbraScraps): ragged, no edge of them straight, eaten away as they go. INSTANCE_CUSTOM: share of its life
// that is over, seed.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 body_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
uniform vec4 rim_color : source_color = vec4(0.6, 0.25, 1.0, 1.0);

varying vec2 own;

void vertex() {
	own = INSTANCE_CUSTOM.xy;
}

void fragment() {
	float lump = texture(smoke_tex, UV * 0.55 + own.y * 5.0).r;
	float thread = texture(smoke_tex, UV * 0.8 + own.yx * 3.0).g;
	vec2 p = (UV - vec2(0.5, 0.5)) * vec2(2.6, 1.9);
	float left = 1.15 - length(p) * 0.75 + (lump - 0.6) * 1.1 - own.x * 0.95;
	if (left < 0.0) {
		discard;
	}
	float turned = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.4);
	float edge = 1.0 - smoothstep(0.0, 0.22, left);
	ALBEDO = mix(body_color.rgb, rim_color.rgb, clamp(edge * (0.35 + thread) + turned * 0.5 * thread, 0.0, 1.0));
}
