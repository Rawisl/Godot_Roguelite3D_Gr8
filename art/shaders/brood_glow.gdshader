shader_type spatial;
// Light in the air round something of the Brood Queen's that burns (BroodGlow): a soft round of it that faces the
// camera, uneven with the noise of her fire.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://art/shaders/brood_fire.gdshaderinc"

// Set by the script: how bright, seconds, and how much of it is a hard white middle.
uniform float power = 1.0;
uniform float clock = 0.0;
uniform float heart : hint_range(0.0, 1.0) = 0.3;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(size.x, 0.0, 0.0, 0.0), vec4(0.0, size.y, 0.0, 0.0), vec4(0.0, 0.0, size.z, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x) / 6.2831853;
	float rays = texture(noise_texture, vec2(angle * 2.0 + clock * 0.03, r * 0.18 - clock * 0.22)).b;
	float fall = pow(max(0.0, 1.0 - r), 2.2) * (0.72 + 0.56 * rays);
	float white = pow(max(0.0, 1.0 - r / max(heart, 0.01)), 1.5);
	ALBEDO = (glow_color.rgb * fall + core_color.rgb * white * heart) * power;
}
