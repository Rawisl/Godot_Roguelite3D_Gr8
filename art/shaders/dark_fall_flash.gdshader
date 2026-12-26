shader_type spatial;
// The last light of the crystal (DarkFall): a soft ball of light with a few rays, facing the camera.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(0.45, 0.8, 1.0, 1.0);
uniform float strength = 0.0;
uniform float turn = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float d = length(at);
	float angle = atan(at.y, at.x) + turn;
	float rays = pow(abs(sin(angle * 3.5) * sin(angle * 5.0 + 1.3)), 3.0);
	float rim = smoothstep(1.0, 0.55, d);
	float glow = exp(-d * d * 9.0) + rays * exp(-d * 2.6) * 0.8;
	ALBEDO = mix(glow_color.rgb, vec3(1.0), exp(-d * d * 30.0));
	ALPHA = clamp(glow * rim * strength, 0.0, 1.0);
}
