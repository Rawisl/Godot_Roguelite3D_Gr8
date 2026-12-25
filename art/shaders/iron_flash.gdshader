shader_type spatial;
// The light of iron striking (IronWave): a white heart with rays of uneven length, always turned to the camera. Light only,
// it has no edge.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 glow_color : source_color = vec4(0.95, 0.26, 0.06, 1.0);
// Set by the script: 0 to 1 over its life, and a number of its own.
uniform float share = 0.0;
uniform float own = 0.0;

void vertex() {
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x) / 6.2831853;
	float ray = texture(noise_texture, vec2(0.13 + own, turn * 2.0 + own)).b * texture(noise_texture, vec2(own * 3.0, turn * 5.0)).a;
	float reach = mix(0.25, 1.0, ray * 1.5);
	float light = pow(max(1.0 - r / reach, 0.0), 1.6) * 0.9 + pow(max(1.0 - r * 1.5, 0.0), 2.5);
	light *= pow(1.0 - share, 1.5);
	ALBEDO = glow_color.rgb * light * 1.5 + core_color.rgb * light * light * 1.2;
	ALPHA = clamp(light * 1.5, 0.0, 1.0);
}
