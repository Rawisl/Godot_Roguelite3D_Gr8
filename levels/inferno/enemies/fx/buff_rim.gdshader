shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

// Laid over a demon the flame elemental has set alight: its edges burn, and heat runs up it.
uniform float fade = 1.0;

varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float lick = sin(spot.y * 9.0 - TIME * 9.0 + sin(spot.x * 5.0 + TIME * 3.0) * 1.6 + sin(spot.z * 5.0) * 1.6);
	float heat = smoothstep(0.55, 1.0, lick);
	ALBEDO = mix(vec3(1.0, 0.24, 0.02), vec3(1.0, 0.8, 0.25), heat);
	ALPHA = fade * clamp(rim * 0.8 + heat * 0.18, 0.0, 1.0);
}
