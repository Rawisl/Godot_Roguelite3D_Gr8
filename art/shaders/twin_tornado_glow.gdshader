shader_type spatial;
// The light of a whirlwind of the twin blades, on one upright piece that turns to the camera, with UV in metres from
// its foot: a soft violet haze round it while it lives, and as it ends a thin column of white-violet light that opens
// and is gone within an eighth of a second, with thin blue rays that shoot off from its foot.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/twin_tornado.gdshaderinc"

uniform float haze_alpha : hint_range(0.0, 1.0) = 0.3;
uniform float column_time = 0.13;
uniform float ray_time = 0.24;
// Below 1 with "Reduce flashing".
uniform float power = 1.0;

varying vec2 p;
varying flat float grown;
varying flat float strike_age;

void vertex() {
	p = UV;
	grown = INSTANCE_CUSTOM.x;
	strike_age = INSTANCE_CUSTOM.y;
	vec3 foot = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 side = normalize(cross(up, -foot));
	VERTEX = foot + side * p.x * length(MODEL_MATRIX[0].xyz) + up * p.y * length(MODEL_MATRIX[1].xyz);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float up = p.y / 2.7;
	float wide = mix(0.75, 1.5, smoothstep(0.2, 1.0, up));
	float live = grown * (strike_age < 0.0 ? 1.0 : 1.0 - smoothstep(0.1, 0.4, strike_age));
	float haze = exp(-pow(p.x / wide, 2.0) * 2.2) * smoothstep(-0.25, 0.25, p.y) * (1.0 - smoothstep(0.75, 1.25, up)) * haze_alpha * live;
	vec4 acc = vec4(light_color.rgb * haze, haze * 0.25);
	if (strike_age >= 0.0) {
		float t = clamp(strike_age / column_time, 0.0, 1.0);
		float half_wide = mix(0.07, 0.46, smoothstep(0.15, 0.75, t)) * (1.0 + 0.7 * exp(-max(p.y, 0.0) * 5.0));
		float edge = abs(p.x) / half_wide;
		float top = 1.0 - smoothstep(3.4, 5.0, p.y);
		float on = (1.0 - smoothstep(0.7, 1.0, t)) * top * smoothstep(-0.12, 0.02, p.y) * power;
		float core = (1.0 - smoothstep(0.55, 1.0, edge)) * on;
		float glow = exp(-max(edge - 0.6, 0.0) * 1.7) * on * 0.75;
		acc = vec4(light_color.rgb * glow, glow * 0.4) + acc * (1.0 - glow * 0.4);
		acc = vec4(white_color.rgb * 1.3 * core, core) + acc * (1.0 - core);
		// The rays: each its own way and length, running outward.
		float q = clamp(strike_age / ray_time, 0.0, 1.0);
		vec2 from_foot = p - vec2(0.0, 0.1);
		float turn = atan(from_foot.y, from_foot.x);
		float far = length(from_foot);
		float rays = 0.0;
		for (int i = 0; i < 6; i++) {
			float k = float(i);
			float way = mix(0.12, 1.05, fract(k * 0.618 + 0.13));
			way = i % 2 == 0 ? way : 3.1416 - way;
			float off = abs(turn - way) * far;
			float tip = mix(0.6, 2.4 + fract(k * 0.37) * 1.2, 1.0 - pow(1.0 - q, 2.0));
			float back = tip - mix(1.0, 0.35, q);
			rays = max(rays, (1.0 - smoothstep(0.0, 0.035, off)) * smoothstep(back - 0.5, back + 0.3, far) * (1.0 - smoothstep(tip - 0.1, tip, far)));
		}
		rays *= (1.0 - smoothstep(0.55, 1.0, q)) * power;
		acc = vec4(mix(blue_color.rgb, white_color.rgb, 0.45) * rays, rays * 0.5) + acc * (1.0 - rays * 0.5);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
