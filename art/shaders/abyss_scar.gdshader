shader_type spatial;
// What a blade of the abyss leaves on the ground it passed over (AbyssScar): stone scorched black, with embers glowing in
// the middle of it that go out one by one. Soft and uneven all over, no drawn edge. UV.x runs along the cut, UV.y across.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.8, 0.78, 1.0);
uniform vec4 glow_color : source_color = vec4(0.7, 0.05, 0.18, 1.0);
uniform vec4 soot_color : source_color = vec4(0.03, 0.02, 0.035, 1.0);
uniform float soot : hint_range(0.0, 1.0) = 0.62;
// Share of its width that glows, and grains of ember for each metre.
uniform float hot_width : hint_range(0.0, 1.0) = 0.3;
uniform float grains = 9.0;
// Set by the script: metres long and wide, how far it is drawn, how hot it still is, and 1 to 0 as it goes.
uniform vec2 size = vec2(5.0, 0.8);
uniform float share = 1.0;
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;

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
	vec2 at = vec2(UV.x * size.x, (UV.y - 0.5) * size.y) + seed;
	float rough = noise(at * vec2(1.6, 4.0)) * 0.6 + noise(at * vec2(5.0, 11.0)) * 0.4;
	// Thin where the blade came down and where it left.
	float body = pow(max(sin(3.14159 * pow(UV.x, 0.8)), 0.0), 0.6);
	float off = abs(UV.y - 0.5) * 2.0 / max(body, 0.01);
	float drawn = smoothstep(0.0, 0.03, share - UV.x);
	float burnt = (1.0 - smoothstep(0.25, 1.0, off + (rough - 0.5) * 0.9)) * soot;
	// It has been cooling for longer where the cut began.
	float warm = clamp(heat * 1.25 - (1.0 - UV.x) * 0.25, 0.0, 1.0);
	float middle = 1.0 - smoothstep(0.0, hot_width, off + (rough - 0.5) * 0.35);
	float grain = noise(at * grains) * 0.65 + noise(at * grains * 2.7) * 0.35;
	float ember = middle * smoothstep(1.0 - warm, 1.0 - warm + 0.25, grain + 0.15);
	vec3 color = mix(soot_color.rgb, glow_color.rgb * mix(0.7, 1.5, warm), ember);
	color = mix(color, core_color.rgb, ember * smoothstep(0.75, 1.0, warm) * (1.0 - smoothstep(0.0, hot_width * 0.5, off)));
	ALBEDO = color;
	ALPHA = max(burnt, ember) * drawn * fade;
}
