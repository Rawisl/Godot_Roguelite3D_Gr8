shader_type spatial;
// A pair of glowing eyes on a quad that always faces the camera: what is seen of an enemy in the dark.
// The same for every kind of unit.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.08, 0.05, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.5, 1.0);
// Half the distance between the eyes, as a share of the quad's width.
uniform float spread : hint_range(0.05, 0.4) = 0.17;
uniform float tilt = 0.35;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = UV - 0.5;
	at.x = abs(at.x) - spread;
	// The outer corners are higher: an angry look.
	at.y += at.x * tilt;
	float d = length(at / vec2(0.13, 0.12));
	float glow = exp(-d * d * 0.9);
	float core = smoothstep(0.75, 0.35, d);
	ALBEDO = glow_color.rgb * glow + core_color.rgb * core;
	ALPHA = clamp(glow + core, 0.0, 1.0);
}
