shader_type canvas_item;
render_mode unshaded;
// Laid over the battlefield at the end of a run: the picture blurs into black, and only the light of
// the number in the middle still shows a little of it.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
/// How far the picture has gone, 0 to 1, and how bright the number shines on it.
uniform float closed : hint_range(0.0, 1.0) = 0.0;
uniform float light : hint_range(0.0, 1.0) = 0.0;
/// Mip level of the full blur.
uniform float blur : hint_range(0.0, 8.0) = 5.0;
/// What is left of the picture away from the number, and what the number adds next to it.
uniform float rest : hint_range(0.0, 1.0) = 0.035;
uniform float lit : hint_range(0.0, 1.0) = 0.16;
uniform vec3 light_color : source_color = vec3(0.949, 0.757, 0.306);
uniform float haze : hint_range(0.0, 1.0) = 0.045;
/// Reach of the light in heights of the screen, along the number and across it.
uniform vec2 reach = vec2(0.62, 0.26);

void fragment() {
	vec2 away = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0) / reach;
	float near = light * exp(-dot(away, away));
	vec3 color = textureLod(screen, SCREEN_UV, blur * closed).rgb;
	color *= mix(1.0, rest + lit * near, closed);
	color += light_color * haze * near;
	// Less than a step of colour of noise, against bands in the dark.
	color += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * closed;
	COLOR = vec4(max(color, vec3(0.0)), 1.0);
}
