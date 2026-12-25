shader_type spatial;
// Light in the air round something hot (DragonHalo): a soft glow with rays in it that turn, for the bloom the renderer
// does not give. Faces the camera.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.6, 0.22, 1.0);
uniform vec4 glow_color : source_color = vec4(0.55, 0.12, 0.72, 1.0);
// Metres it is drawn toward the camera, so the body it is at does not hide it.
uniform float toward_camera = 0.5;
// Set by the script.
uniform float power = 1.0;
uniform float clock = 0.0;

void vertex() {
	vec4 middle = VIEW_MATRIX * MODEL_MATRIX[3];
	middle.xyz -= normalize(middle.xyz) * toward_camera;
	POSITION = PROJECTION_MATRIX * vec4(middle.xyz + VERTEX, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2832;
	float rays = texture(noise_map, vec2(a * 2.0 + clock * 0.05, r * 0.15 - clock * 0.35)).r;
	float fall = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	float heart = pow(clamp(1.0 - r * 2.6, 0.0, 1.0), 1.4);
	ALBEDO = (glow_color.rgb * fall * mix(0.55, 1.5, rays) + core_color.rgb * heart) * power;
	ALPHA = 1.0;
}
