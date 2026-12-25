shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength = 0.0;
uniform float channel_split = 0.0;
uniform float blur = 0.0;
uniform bool mobile_blur = false;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 radial = uv - vec2(0.5);
	float edge = smoothstep(0.13, 0.58, length(radial));
	vec2 offset = radial * edge * strength;
	vec3 rgb = texture(scene, uv).rgb;
	if (channel_split > 0.0) {
		vec2 split = offset * channel_split;
		rgb.r = texture(scene, uv + split).r;
		rgb.b = texture(scene, uv - split).b;
	}
	if (blur > 0.0) {
		// A faint inward trail, keeping most of the sharp image.
		vec2 step_uv = offset * 0.003 * blur;
		// Mobile samples only the midpoint of the trail.
		vec3 trail = texture(scene, uv - 2.0 * step_uv).rgb;
		if (!mobile_blur) {
			trail = (texture(scene, uv - step_uv).rgb + trail + texture(scene, uv - 3.0 * step_uv).rgb) / 3.0;
		}
		rgb = mix(rgb, trail, 0.3 * edge * strength * blur);
	}
	COLOR = vec4(rgb, 1.0);
}
