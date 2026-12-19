shader_type spatial;
// A fire orb drawn from a formula on a quad that always faces the camera: a bright core, an orange
// rim and a ragged edge that licks about. game_time comes from the effect, so it holds on Pause.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.9, 0.55, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float game_time = 0.0;
// 1 lets the edge lick about, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;
// 0 to 1 as the orb forms, and its fade out.
uniform float grow = 1.0;
uniform float fade = 1.0;

void vertex() {
	VERTEX.xy *= grow;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float ang = atan(p.y, p.x);
	float lick = sin(ang * 5.0 + game_time * 13.0) * 0.06 + sin(ang * 9.0 - game_time * 9.0) * 0.04;
	float r = length(p) + lick * flicker;
	float core = smoothstep(0.5, 0.0, r);
	float body = smoothstep(1.0, 0.3, r);
	float a = (body * 0.8 + core) * fade;
	ALBEDO = mix(rim_color.rgb, core_color.rgb, core) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
