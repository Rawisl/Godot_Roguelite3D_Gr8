shader_type spatial;
// The path a sword has just cut through the air (AbyssTrail). UV.x is how old a place is, 0 at the blade to 1 where it
// ends; UV.y runs from the point of the sword to its hilt.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.01, 0.1, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.9;
// Set by the script, 1 to 0 as it goes out.
uniform float fade = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// Drawn out in streaks along the way the sword went.
	float streak = noise(vec2(UV.x * 2.5, UV.y * 16.0)) * 0.6 + noise(vec2(UV.x * 5.0, UV.y * 41.0)) * 0.4;
	float left = fade * (1.0 - UV.x) - (1.0 - streak) * 0.5 - UV.y * 0.42;
	if (left < 0.0) {
		discard;
	}
	float heat = clamp(left * 1.25 - UV.y * 0.5, 0.0, 1.0);
	vec3 color = mix(ink_color.rgb, glow_color.rgb, smoothstep(0.0, 0.25, heat));
	color = mix(color, min(glow_color.rgb * 1.7, vec3(1.0)), smoothstep(0.3, 0.6, heat));
	color = mix(color, core_color.rgb, smoothstep(0.8, 0.98, heat));
	ALBEDO = color;
	ALPHA = strength * smoothstep(0.0, 0.12, left);
}
