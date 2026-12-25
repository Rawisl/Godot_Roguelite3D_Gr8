shader_type spatial;
// Spikes of shadow (UmbraSpikes): near black at the foot, veins of violet light in them, the point frayed. As they go they are
// eaten away from the point down.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D smoke_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 foot_color : source_color = vec4(0.02, 0.012, 0.05, 1.0);
uniform vec4 body_color : source_color = vec4(0.42, 0.14, 0.86, 1.0);
uniform vec4 edge_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform float dark_to : hint_range(0.0, 1.5) = 0.8;
uniform float vein_light : hint_range(0.0, 2.0) = 1.0;
// Set by the script, 0 to 1.
uniform float gone = 0.0;

varying float own;

void vertex() {
	own = fract(MODEL_MATRIX[3].x * 0.73 + MODEL_MATRIX[3].z * 0.41);
}

void fragment() {
	vec2 at = vec2(UV.x * 0.6 + own * 3.0, UV.y * 0.55 + own);
	float lump = texture(smoke_tex, at).r;
	float thread = texture(smoke_tex, at * vec2(1.6, 0.8)).g;
	float crack = texture(smoke_tex, at * 1.5 + 0.3).b;
	float left = lump * 0.45 + (1.0 - UV.y) * 0.75 - gone * 1.35 - smoothstep(0.86, 1.0, UV.y) * 0.25;
	if (left < 0.0) {
		discard;
	}
	float turned = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float up = smoothstep(0.0, dark_to, UV.y + (lump - 0.5) * 0.4);
	vec3 color = mix(foot_color.rgb, body_color.rgb * (0.25 + 0.75 * thread), up * 0.8);
	color += edge_color.rgb * crack * vein_light * (0.25 + 0.75 * up);
	color = mix(color, edge_color.rgb, smoothstep(0.5, 1.0, turned) * mix(0.15, 0.75, up) * (0.4 + thread));
	color = mix(color, edge_color.rgb * 1.3, (1.0 - smoothstep(0.0, 0.1, left)) * step(0.01, gone));
	ALBEDO = color;
}
