shader_type spatial;
// Air cut open by a charge: a bright bow shell at the nose and thin lines of wind that slide back
// along the body and trail off behind it. UV.x runs round the body, UV.y from the nose (0) to the end
// of the trail (1). travel is the metres ridden, so the wind stands still when the rider does.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 nose_color : source_color = vec4(1.0, 0.98, 0.92, 0.8);
uniform vec4 line_color : source_color = vec4(0.95, 0.95, 0.92, 0.7);
uniform vec4 elite_color : source_color = vec4(0.7, 0.36, 1.0, 1.0);
uniform float elite : hint_range(0.0, 1.0) = 0.0;
uniform float lanes = 20.0;
// Share of a lane's width, and of its length, that is wind.
uniform float line_width : hint_range(0.0, 1.0) = 0.3;
uniform float line_length : hint_range(0.0, 1.0) = 0.45;
uniform float nose : hint_range(0.0, 0.5) = 0.1;
uniform float travel = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	float lane = floor(UV.x * lanes);
	float across = abs(fract(UV.x * lanes) - 0.5) * 2.0;
	float pick = hash(lane + 1.0);
	float along = fract(UV.y * (1.2 + pick) - travel * (0.22 + 0.12 * pick) + pick * 7.0);
	// Each line is a sliver: pointed where it starts and where it ends.
	float sliver = along / line_length;
	bool line = sliver < 1.0 && across < line_width * sin(3.14159 * clamp(sliver, 0.0, 1.0));
	bool shell = UV.y < nose * (0.7 + 0.6 * pick);
	if (!line && !shell) {
		discard;
	}
	vec4 color = shell ? nose_color : line_color;
	color.rgb = mix(color.rgb, elite_color.rgb, elite * (shell ? 0.0 : step(0.6, pick)));
	ALBEDO = color.rgb;
	ALPHA = color.a * fade * (shell ? 1.0 : 1.0 - smoothstep(0.45, 1.0, UV.y));
}
