shader_type canvas_item;
// Full-screen weather layer drawn under the HUD: rain streaks, blown dust, low mist and a tint.
// Everything is procedural so it costs one pass and no textures, which keeps the web build smooth.

uniform float rain : hint_range(0.0, 1.0) = 0.0;
uniform float sand : hint_range(0.0, 1.0) = 0.0;
uniform float mist : hint_range(0.0, 1.0) = 0.0;
// How far the dust has blown along sand_dir; the script moves it at a steady speed.
uniform float sand_shift = 0.0;
// Direction the dust blows across the screen, y pointing down; the streaks lie along it.
uniform vec2 sand_dir = vec2(1.0, 0.0);
uniform vec4 tint : source_color = vec4(0.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rain_color : source_color = vec3(0.78, 0.84, 0.92);
uniform vec3 sand_color : source_color = vec3(0.78, 0.6, 0.36);
uniform vec3 mist_color : source_color = vec3(0.86, 0.88, 0.9);
// Screen width over height, so streaks keep their shape on any window.
uniform float aspect = 1.7778;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// One layer of falling streaks: columns of drops, each column at its own speed and phase.
float rain_layer(vec2 uv, float columns, float speed, float length, float seed) {
	vec2 p = vec2(uv.x * aspect, uv.y);
	p.x += p.y * 0.22; // slant
	float column = floor(p.x * columns);
	float local_x = fract(p.x * columns);
	float rnd = hash(vec2(column, seed));
	float y = fract(p.y * 1.2 - TIME * speed * (0.8 + rnd * 0.4) + rnd * 7.0);
	float drop = smoothstep(0.0, length * 0.3, y) * (1.0 - smoothstep(length * 0.3, length, y));
	float width = 1.0 - smoothstep(0.0, 0.09, abs(local_x - 0.5));
	return drop * width * step(0.35, rnd);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 color = tint.rgb;
	float alpha = tint.a;

	if (mist > 0.001) {
		float drift = noise(vec2(uv.x * 3.0 * aspect - TIME * 0.05, uv.y * 4.0))
				* 0.6 + noise(vec2(uv.x * 7.0 * aspect + TIME * 0.08, uv.y * 9.0)) * 0.4;
		float low = smoothstep(0.35, 1.0, uv.y);
		float m = mist * (0.25 + 0.55 * low) * (0.55 + 0.45 * drift);
		color = mix(color, mist_color, m / max(alpha + m, 0.001));
		alpha = alpha + m * (1.0 - alpha);
	}
	if (sand > 0.001) {
		vec2 p = vec2(uv.x * aspect, uv.y);
		vec2 dir = normalize(sand_dir);
		float along = dot(p, dir);
		float across = dot(p, vec2(-dir.y, dir.x));
		float gust = noise(vec2(along * 2.0 - sand_shift * 1.6, across * 6.0));
		float streak = noise(vec2(along * 4.0 - sand_shift * 3.5, across * 60.0 + noise(vec2(along * 0.7, TIME * 0.3)) * 6.0));
		float s = sand * (0.32 + 0.25 * gust + 0.18 * smoothstep(0.6, 1.0, streak));
		color = mix(color, sand_color, s / max(alpha + s, 0.001));
		alpha = alpha + s * (1.0 - alpha);
	}
	if (rain > 0.001) {
		float r = rain_layer(uv, 55.0, 2.4, 0.12, 1.0) * 0.55
				+ rain_layer(uv, 90.0, 3.1, 0.08, 2.0) * 0.35
				+ rain_layer(uv, 140.0, 3.8, 0.05, 3.0) * 0.2;
		r *= rain;
		color = mix(color, rain_color, r / max(alpha + r, 0.001));
		alpha = alpha + r * (1.0 - alpha);
	}
	if (flash > 0.001) {
		color = mix(color, vec3(0.9, 0.93, 1.0), flash / max(alpha + flash, 0.001));
		alpha = alpha + flash * 0.35 * (1.0 - alpha);
	}
	COLOR = vec4(color, clamp(alpha, 0.0, 1.0));
}
