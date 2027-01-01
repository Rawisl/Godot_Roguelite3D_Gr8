shader_type spatial;
render_mode cull_disabled;
// A sheet of paper that burns away from its top edge down: a glowing line eats it, with a scorched rim under the line.

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
// The sheet the mouse is on is lit up this much.
uniform float shine : hint_range(0.0, 1.0) = 0.0;
uniform vec4 ember_color : source_color = vec4(1.0, 0.55, 0.12, 1.0);
uniform vec4 scorch_color : source_color = vec4(0.07, 0.035, 0.02, 1.0);
uniform float ember_strength = 4.0;
uniform float ember_width : hint_range(0.0, 0.2) = 0.035;
uniform float scorch_width : hint_range(0.0, 0.4) = 0.2;
uniform float ragged : hint_range(0.0, 0.6) = 0.22;
uniform float grain_scale = 1.1;

void fragment() {
	vec4 sheet = texture(picture, UV);
	float height = mix(UV.y, texture(grain, UV * vec2(1.0, 1.5) * grain_scale).r, ragged);
	float left = height - mix(-scorch_width, 1.05, burn);
	if (sheet.a < 0.5 || left < 0.0) {
		discard;
	}
	float ember = 1.0 - smoothstep(0.0, ember_width, left);
	float scorch = 1.0 - smoothstep(ember_width * 0.5, scorch_width, left);
	ALBEDO = mix(sheet.rgb, scorch_color.rgb, scorch);
	ROUGHNESS = 0.95;
	EMISSION = ember_color.rgb * ember * ember_strength + sheet.rgb * shine * (1.0 - scorch);
}
