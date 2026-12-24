shader_type spatial;
// Two lines down the edges of a strip while a blow winds up, with light running along them: veins of blood, threads of
// energy, or scratches in iron. Local metres, the strip along +Z.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Set per mesh from a DemonFxLook.
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.72, 0.25, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.12, 1.0);
// Set by the script (demon_ground_sign.gd): metres, then 0 to 1 over its time, seconds, and 1 to 0 as it lets go.
uniform float reach = 3.0;
uniform float box_width = 1.2;
uniform float share = 0.0;
uniform float age = 0.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
// Metres: how far in from the edge, how wide, how much they wander.
uniform float inset = 0.16;
uniform float line_width = 0.09;
uniform float wander = 0.09;
// 1 runs away from the demon, -1 back to it.
uniform float run_way = 1.0;
uniform float run_speed = 4.0;
uniform float pulse_gap = 1.5;
// 1 breaks the lines up into scratches.
uniform float broken : hint_range(0.0, 1.0) = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float side = step(0.0, at.x);
	float bend = (noise(vec2(at.y * 2.2, seed + side * 9.0)) - 0.5) * 2.0 * wander;
	float gap = abs(box_width * 0.5 - inset - abs(at.x) - bend);
	float line = 1.0 - smoothstep(line_width * 0.4, line_width, gap);
	float whole = smoothstep(0.35, 0.5, noise(vec2(at.y * 6.0, seed + side * 5.0)));
	line *= mix(1.0, whole, broken);
	float along = run_way > 0.0 ? at.y : reach - at.y;
	float front = reach * min(share * 2.5, 1.0) + 0.3;
	float drawn = 1.0 - smoothstep(front - 0.3, front, along);
	float pulse = smoothstep(0.5, 0.95, fract((along - age * run_speed) / pulse_gap));
	vec3 color = mix(ink_color.rgb, glow_color.rgb, 0.45 + 0.55 * pulse);
	ALBEDO = mix(color, core_color.rgb, pulse * mix(0.3, 0.9, share));
	ALPHA = line * drawn * mix(0.65, 1.0, pulse) * fade;
}
