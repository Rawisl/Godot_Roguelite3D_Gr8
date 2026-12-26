shader_type spatial;
// The thin arcs of wind round a whirlwind of the twin blades (twin_tornado_mesh.gd). UV.x runs along an arc, the way
// the wind goes, UV.y across it; UV2.x is a number of its own, UV2.y its kind: 0 the pale ones that sweep by while the
// whirlwind lives, 1 the long dark ones it breaks up into, blue along their edge, the low ones last.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/twin_tornado.gdshaderinc"

// Turns a second of the pale arcs and of the dark ones.
uniform float sweep = 1.0;
uniform float last_sweep = 0.75;
// Seconds the last arc lasts.
uniform float broken_time = 0.72;
uniform float wind_alpha : hint_range(0.0, 1.0) = 0.42;

varying vec2 at;
varying flat vec2 own;
varying flat float shown;
varying flat float aged;

void vertex() {
	float now = own_clock(COLOR.a);
	float grown = INSTANCE_CUSTOM.x;
	float broken_age = COLOR.b;
	at = UV;
	own = UV2;
	float speed = mix(0.8, 1.25, fract(UV2.x * 5.7));
	vec3 p = VERTEX;
	float height = p.y;
	if (UV2.y < 0.5) {
		// Each comes, sweeps by and goes on its own time.
		float t = fract(now * mix(0.8, 1.3, UV2.x) + UV2.x * 3.0);
		p.xz *= mix(0.85, 1.15, t);
		p = turned(p, 6.2831853 * now * sweep * speed);
		shown = sin(3.1416 * t) * grown * (broken_age < 0.0 ? 1.0 : 0.0);
		aged = t;
	} else {
		float last = broken_time * mix(1.0, 0.55, clamp(height / 2.4, 0.0, 1.0));
		aged = clamp(broken_age / last, 0.0, 1.0);
		p.xz *= mix(0.75, 1.3, 1.0 - pow(1.0 - aged, 2.5));
		p.y += aged * 0.15 * height;
		p = turned(p, 6.2831853 * (now * last_sweep * speed + UV2.x));
		shown = step(0.0, broken_age) * step(aged, 0.999);
	}
	p.xz += inverse(mat2(MODEL_MATRIX[0].xz, MODEL_MATRIX[2].xz)) * bent(height, INSTANCE_CUSTOM.zw, now);
	VERTEX = p;
}

void fragment() {
	float ends = smoothstep(0.0, 0.35, at.x) * smoothstep(0.0, 0.12, 1.0 - at.x);
	float side = 1.0 - abs(at.y * 2.0 - 1.0);
	float streak = texture(noise_tex, vec2(at.x * 0.55 + own.x * 4.0, at.y * 0.35 + own.x)).r;
	vec4 acc;
	if (own.y < 0.5) {
		float a = ends * smoothstep(0.0, 0.7, side) * smoothstep(0.25, 0.8, streak) * shown * wind_alpha;
		acc = vec4(mix(wind_color.rgb, light_color.rgb, 0.3) * a, a * 0.7);
	} else {
		float thin = aged * 0.75;
		float a = ends * smoothstep(thin, thin + 0.25, side + (streak - 0.5) * 0.4) * shown * (1.0 - smoothstep(0.7, 1.0, aged));
		float hot = smoothstep(0.45, 0.8, at.y + (streak - 0.5) * 0.3) * (1.0 - smoothstep(0.35, 0.9, aged) * 0.6);
		vec3 c = mix(hollow_color.rgb, mix(blue_color.rgb, light_color.rgb, 0.25), hot);
		c = mix(c, rim_color.rgb, (1.0 - smoothstep(0.0, 0.25, aged)) * 0.6);
		acc = vec4(c * a, a * 0.92);
	}
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
