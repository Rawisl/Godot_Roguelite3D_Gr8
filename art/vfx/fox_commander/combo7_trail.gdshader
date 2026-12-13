shader_type spatial;
// Test slash effect laid on a hit's whole sweep path. UV.x runs along the sweep (0 where it
// starts, 1 where it ends), UV.y across the blade (0 at the hand side, 1 at the tip).
// The script moves `head` from 0 to 1 over the sweep, on its own clock, then raises `fade`.
// Layers, measured back from the head:
// - base: a white band just behind the head, short;
// - edge: a bright thin line along the tip side, longer;
// - support: a faint wash in the sword colour behind both, eaten away by noise (erosion)
//   the further back it is and, at the end, everywhere as `fade` rises.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.94, 0.97, 1.0, 1.0);
uniform vec4 support_color : source_color = vec4(0.5412, 0.5922, 0.651, 1.0);
uniform float head = 0.0;
uniform float fade = 0.0;
// Length of the visible tail, as a part of the whole sweep.
uniform float tail = 0.7;
// How far back each layer reaches (0..1 of the tail).
uniform float base_length = 0.16;
uniform float edge_length = 0.55;
uniform float edge_width = 0.05;
uniform float base_from = 0.72;
uniform float support_opacity : hint_range(0.0, 1.0) = 0.40;
uniform vec2 erosion_scale = vec2(6.0, 18.0);
uniform float erosion_start = 0.15;
uniform float erosion_soft = 0.12;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	if (UV.y > 1.0) {
		float release = clamp((head - UV.x) * 0.8 + fade, 0.0, 1.0);
		VERTEX += NORMAL * release * (UV.y > 2.0 ? 0.24 : 0.12);
	}
}

void fragment() {
	float behind = head - UV.x;
	if (behind < 0.0) {
		discard;
	}
	float age = clamp(behind / tail, 0.0, 1.0);
	float across = UV.y;
	float n = noise(vec2(UV.x * erosion_scale.x * 3.0, across * erosion_scale.y)) * 0.65
		+ noise(vec2(UV.x * erosion_scale.x * 7.0, across * erosion_scale.y * 2.1)) * 0.35;
	float eat = max(smoothstep(erosion_start, 1.0, age), fade);
	float keep = smoothstep(eat - erosion_soft, eat + erosion_soft, n);

	float support = support_opacity * (1.0 - age) * keep * smoothstep(0.0, 0.25, across);
	float base = (1.0 - smoothstep(0.0, base_length, age)) * smoothstep(base_from - 0.15, base_from, across)
		* (1.0 - fade);
	float edge = (1.0 - smoothstep(0.0, edge_length, age)) * smoothstep(1.0 - edge_width, 1.0, across)
		* mix(1.0, keep, 0.6);

	vec3 light = support_color.rgb * support * (1.0 - max(base, edge));
	light += base_color.rgb * base + edge_color.rgb * edge * (1.0 - base);
	ALPHA = max(max(support, base), edge);
	ALBEDO = light / max(ALPHA, 0.0001);
	if (across > 2.0) {
		ALBEDO = mix(support_color.rgb, vec3(1.0), 0.5);
		ALPHA = 0.76 * (1.0 - fade) * (1.0 - 0.48 * age);
	} else if (across > 1.0) {
		float radial = (across - 1.0);
		float band = smoothstep(0.02, 0.22, radial) * (1.0 - smoothstep(0.48, 0.98, radial));
		float wisps = 0.35 + noise(vec2(UV.x * 16.0, radial * 2.5)) * 0.65;
		float taper = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x));
		ALBEDO = support_color.rgb;
		ALPHA = 0.29 * band * wisps * taper * (1.0 - fade) * (1.0 - 0.8 * age);
	}
}
