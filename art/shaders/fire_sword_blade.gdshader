shader_type spatial;
// The fire that always burns on the fire sword's blade, drawn on one quad that faces the camera and lies
// along the blade (sword_blade.gd). Three layers, from the blade out:
// - Core: a white-yellow band from the guard to the tip that sits on the blade, its thickness never still.
// - Flames: tongues that leave the core, lean up whichever way the blade points and trail behind it when it
//   moves (lag_guard, lag_tip: how far behind the blade the air around each end still is, in world metres).
// - Smoke and glow: a brown-orange haze that thins out with the distance.
// Premultiplied alpha lets the smoke cover while the fire only adds light.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, skip_vertex_transform;

#include "res://art/shaders/fire_sword.gdshaderinc"
#include "res://art/shaders/sword_fx_blade.gdshaderinc"

// Metres: half the core's width, how high the flames rise, how far the haze reaches.
uniform float core_width = 0.09;
uniform float flame_width = 0.2;
uniform float flame_rise = 0.3;
uniform float haze_reach = 0.42;
uniform float haze_alpha = 0.3;
// How thick the flames are: 1 hides the blade, less lets its steel show through them.
uniform float flame_alpha : hint_range(0.0, 1.0) = 1.0;
// How bright the core is: 1 a white-hot band, less a soft shine on the steel.
uniform float core_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float flow_speed = 1.5;

void fragment() {
	float v = clamp(at.y / max(blade_length, 0.001), 0.0, 1.0);
	float d = from_blade(at);
	// Each end of the core draws in to a point, the guard less than the tip.
	float ends = smoothstep(-0.05, 0.12, at.y) * (1.0 - smoothstep(blade_length - 0.16, blade_length + 0.06, at.y) * 0.8);
	float beat = texture(noise_tex, vec2(at.y * 0.8 - clock * 0.9, clock * 0.37)).r;
	float nick = texture(noise_tex, vec2(at.y * 2.6 - clock * 1.7, at.x * 1.2 + clock * 0.5)).b;
	float w = core_width * mix(0.6, 1.25, beat) * mix(0.8, 1.2, nick) * mix(0.35, 1.0, ends) * min(power, 1.8);
	float core = (1.0 - smoothstep(w * mix(0.0, 0.55, core_alpha), w, d)) * core_alpha;

	// The flames fill the way from the blade to where it leans: up, and back to where the blade was.
	vec2 lean = up * flame_rise * mix(0.6, 1.3, beat) + mix(lag_a, lag_b, v);
	float body = 0.0;
	for (int i = 0; i < 5; i++) {
		float h = float(i) * 0.25;
		float near = 1.0 - from_blade(at - lean * h) / (flame_width * (1.0 - h * 0.55));
		body = max(body, near - h * 0.35);
	}
	vec2 rise = normalize(lean + vec2(0.0001, 0.0002));
	vec2 grain = vec2(dot(at, vec2(rise.y, -rise.x)), dot(at, rise));
	float tongues = texture(noise_tex, vec2(grain.x * 1.5 + beat * 0.12, grain.y * 0.75 - clock * flow_speed * 0.5)).r * 0.6
			+ texture(noise_tex, vec2(grain.x * 3.4 - clock * 0.13, grain.y * 1.5 - clock * flow_speed)).g * 0.4;
	// The noise only tears the flames where they are: none of it burns by itself beside the blade.
	float torn = (tongues - 0.6) * 1.3 * smoothstep(0.0, 0.3, body);
	float flame = clamp((body * 1.15 + torn) * power, 0.0, 1.2);
	float flame_a = smoothstep(0.04, 0.3, flame) * flame_alpha;

	float far = clamp(1.0 - d / haze_reach, 0.0, 1.0);
	float cloud = texture(noise_tex, at * 0.7 - up * clock * 0.22 + vec2(0.3, clock * 0.04)).r;
	float haze = far * far * mix(0.35, 1.25, cloud) * haze_alpha * min(power, 1.5);

	vec3 haze_rgb = mix(deep_color.rgb, flame_color.rgb, far * 0.7);
	vec4 acc = vec4(haze_rgb * haze, haze * 0.45);
	float heat = 0.3 + flame * 0.5;
	acc = vec4(fire_ramp(heat) * flame_a, flame_a * fire_cover(heat)) + acc * (1.0 - flame_a * fire_cover(heat));
	acc = vec4(fire_ramp(0.72 + 0.4 * clamp(1.3 - d / max(w, 0.001), 0.0, 1.0)) * core, core) + acc * (1.0 - core);
	acc *= smoothstep(0.0, 0.16, over_floor) * step(0.01, power);
	ALBEDO = acc.rgb * brightness;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
