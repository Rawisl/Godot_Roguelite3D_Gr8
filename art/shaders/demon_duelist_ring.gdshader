shader_type spatial;
// The ground of the duel: a burning edge, a band of blade signs that turns, a second one against it, two crossed swords in
// the middle that flare as the ring opens and then stay faint, and embers drawn along the ground. On a 1 x 1 plane
// scaled to its reach.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 rim_color : source_color = vec4(1.0, 0.62, 0.12, 0.95);
uniform vec4 fill_color : source_color = vec4(0.28, 0.05, 0.02, 0.28);
uniform vec4 runner_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
// The edge while the commander is outside.
uniform vec4 wrath_color : source_color = vec4(1.0, 0.16, 0.08, 1.0);
uniform float signs = 20.0;
uniform float sigil_alpha : hint_range(0.0, 1.0) = 0.22;
// Set by the script: rounds the signs have turned, how far it is open, 1 to 0 as it goes, and how far its wrath is up.
uniform float turn = 0.0;
uniform float drawn : hint_range(0.0, 1.0) = 1.0;
uniform float fade = 1.0;
uniform float wrath = 0.0;
// How bright the swords flare on this beat, 0 to 1.
uniform float pulse = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float line(float gap, float wide) {
	return 1.0 - smoothstep(wide * 0.5, wide, abs(gap));
}

// A sword lying along +Y with its point at the top, half a unit long: blade, guard, grip.
float sword(vec2 p) {
	float blade_wide = 0.03 * clamp((0.52 - p.y) / 0.2, 0.0, 1.0);
	float blade = step(-0.2, p.y) * (1.0 - smoothstep(blade_wide * 0.8, blade_wide + 0.004, abs(p.x))) * step(p.y, 0.52);
	float guard = (1.0 - smoothstep(0.011, 0.015, abs(p.y + 0.21))) * step(abs(p.x), 0.1 - abs(p.y + 0.21));
	float grip = step(-0.36, p.y) * step(p.y, -0.21) * (1.0 - smoothstep(0.011, 0.015, abs(p.x)));
	return max(blade, max(guard, grip));
}

mat2 spun(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float round_at = atan(p.y, p.x) / 6.2831853;
	vec3 edge_color = mix(rim_color.rgb, wrath_color.rgb, wrath);

	// The edge licks inward.
	float lick = noise(vec2(round_at * 60.0, r * 8.0 - TIME * 1.6)) * 0.6 + noise(vec2(round_at * 130.0, r * 14.0 - TIME * 2.6)) * 0.4;
	float burn = smoothstep(0.86 - 0.05 * wrath, 0.985, r + (lick - 0.5) * 0.09);
	float rim = line(r - 0.978, 0.014);

	// Blades standing on a line, each pointing out, turning one way; short strokes turning the other.
	float cell = fract((round_at + turn) * signs) - 0.5;
	float up = (r - 0.79) / 0.085;
	float blades = step(0.0, up) * step(up, 1.0) * (1.0 - smoothstep(0.12, 0.17, abs(cell) / max(1.0 - up, 0.05)));
	float band = max(line(r - 0.785, 0.007), line(r - 0.885, 0.006));
	float strokes = line(r - 0.74, 0.012) * step(0.3, fract((round_at - turn * 1.7) * signs * 1.5));

	float sigil = max(sword(spun(0.785) * p * 1.15), sword(spun(-0.785) * p * 1.15));
	float struck = 1.0 - smoothstep(0.75, 1.0, abs(drawn - 1.0) * 6.0);
	float sigil_light = mix(1.0, sigil_alpha + 0.4 * pulse, smoothstep(0.9, 1.0, drawn));

	float embers = smoothstep(0.72, 0.9, noise(vec2(round_at * 90.0, r * 5.0 + TIME * 0.7))) * smoothstep(0.35, 0.95, r) * 0.45;

	vec3 color = fill_color.rgb;
	float alpha = fill_color.a * smoothstep(0.15, 1.0, r);
	float signs_light = max(blades, max(band, strokes)) * (0.6 + 0.3 * pulse);
	color = mix(color, edge_color, max(signs_light, max(embers, sigil * sigil_light)));
	alpha = max(alpha, max(signs_light, max(embers, sigil * sigil_light)));
	color = mix(color, edge_color, burn);
	alpha = max(alpha, burn * 0.85);
	color = mix(color, runner_color.rgb, max(rim, burn * smoothstep(0.65, 0.9, lick) * 0.7));
	alpha = max(alpha, rim);
	ALBEDO = color;
	ALPHA = alpha * fade * (1.0 - smoothstep(0.99, 1.0, r)) * (0.9 + 0.1 * struck);
}
