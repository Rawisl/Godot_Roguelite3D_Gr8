// The column of light that stands on a boss as its armour bursts, with streaks running up it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 1.0;
// 0 soft, 1 the white core.
uniform float core = 0.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	float column = floor(UV.x * 36.0);
	float run = fract(UV.y * (1.5 + hash(column)) + TIME * (1.6 + 2.0 * hash(column + 7.0)) + hash(column + 3.0));
	float streak = pow(run, 3.0) * step(0.35, hash(column + 11.0));
	// A cylinder's side: UV.y runs from its top (0) to its foot (0.5).
	float height = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	float fade = pow(1.0 - height, 1.4);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float body = mix(0.22 + streak, 0.85, core) * pow(facing, mix(1.0, 2.0, core));
	ALBEDO = mix(tint, vec3(1.0), core * 0.75 + streak * 0.3);
	ALPHA = clamp(body * fade, 0.0, 1.0) * strength;
}
