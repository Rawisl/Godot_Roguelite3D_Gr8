shader_type spatial;
// The blade of fire the last blow sends along the ground (fire_wave.gd): a tall thin edge that stands on its
// tip, leans back and draws long strands of fire behind it, all of them running together where it cuts the
// ground. A few strands burn blue-violet, like the hottest part of a flame. The mesh is a fan of sheets round
// the tip, so it also reads from right behind it, and a pool of light on the ground.
// UV is in metres from the tip: x back along the way it came, y up (on the pool: across and along).
// UV2.x is 1 on the pool; UV2.y a number of its own for each sheet, 0 for the middle one.
// As `age` rises it sinks toward the ground, thins and goes out.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

#include "res://art/shaders/fire_sword.gdshaderinc"

uniform float age : hint_range(0.0, 1.0) = 0.2;
uniform float seed = 0.0;
// Metres: how high the edge stands, how far back it leans, and how far the strands behind it reach.
uniform float arc_height = 2.4;
uniform float arc_length = 1.35;
uniform float body_length = 1.5;
uniform float edge_width = 0.055;
uniform float glow_size = 0.75;
uniform float pool_size = 2.0;
// How strong the sheets beside the middle one are.
uniform float side_strength = 0.5;
uniform float strength = 1.0;

varying vec2 at;
varying flat vec2 sheet;
// The cuts of one blow fly side by side: no two alike.
varying flat float own;

void vertex() {
	at = UV;
	sheet = UV2;
	own = seed + float(INSTANCE_ID) * 0.61;
}

void fragment() {
	float left = 1.0 - smoothstep(0.82, 1.0, age);
	float r = length(at);
	float glow = exp(-r / glow_size * 2.2) * left;
	if (sheet.x > 0.5) {
		float a = clamp(glow * 1.5, 0.0, 1.0) * clamp(1.0 - r / pool_size, 0.0, 1.0);
		ALBEDO = fire_ramp(0.35 + a * 0.6) * a * brightness * strength;
		ALPHA = a * 0.35;
	} else {
		float tall = arc_height * mix(1.0, 0.65, age * age);
		float y = clamp(at.y / tall, 0.0, 1.0);
		float below_top = 1.0 - smoothstep(0.9, 1.0, y);
		float outer = arc_length * pow(y, 2.3);
		float wide = max(body_length * 1.9 * pow(y, 0.75) * pow(1.0 - y, 0.6) * mix(1.0, 0.5, age), 0.004);
		float behind = at.x - outer;
		float v = behind / wide;

		// Strands: long up the blade, thin across it, and streaming up from the tip.
		float grain = own + sheet.y * 0.37;
		float broad = texture(noise_tex, vec2(v * 0.75 + grain, y * 0.32 - clock * 0.9)).r;
		float fine = texture(noise_tex, vec2(v * 2.3 - grain, y * 0.5 - clock * 1.4)).g;
		float s = broad * 0.55 + fine * 0.45;
		float inside = step(0.0, v) * (1.0 - smoothstep(0.55, 1.0, v + (0.5 - s) * 0.5)) * below_top;
		float heat = 0.86 - v * 0.75 + (s - 0.5) * 1.15 - age * 0.3;
		float a = inside * smoothstep(0.12, 0.38, heat);
		vec3 rgb = fire_ramp(heat);
		float blue = smoothstep(0.6, 0.74, fine) * smoothstep(0.1, 0.22, v) * (1.0 - smoothstep(0.45, 0.75, v)) * cool_share;
		rgb = mix(rgb, cool_color.rgb, blue);

		float edge = exp(-abs(behind) / (edge_width * mix(1.5, 0.6, y))) * below_top * mix(0.6, 1.0, broad);
		// A torn thread of fire along the back of the strands.
		float torn = (texture(noise_tex, vec2(y * 1.3 + grain, clock * 0.8)).b - 0.5) * 0.7;
		float thread = exp(-abs(v - 0.72 - torn) * wide / 0.035) * smoothstep(0.1, 0.3, y) * below_top * (1.0 - age);

		vec4 acc = vec4(rgb * a, a * mix(fire_cover(heat), 0.8, blue));
		acc = vec4(fire_ramp(0.62) * thread, thread * 0.7) + acc * (1.0 - thread * 0.7);
		acc = vec4(fire_ramp(0.64 + edge * 0.4 * (1.0 - y * 0.6)) * edge, edge * 0.85) + acc * (1.0 - edge * 0.85);
		acc *= sheet.y == 0.0 ? 1.0 : side_strength;
		if (sheet.y == 0.0) {
			acc = vec4(fire_ramp(0.5 + glow * 0.6) * glow, glow * 0.5) + acc * (1.0 - glow * 0.5);
		}
		acc *= strength * left;
		ALBEDO = acc.rgb * brightness;
		ALPHA = clamp(acc.a, 0.0, 1.0);
	}
}
