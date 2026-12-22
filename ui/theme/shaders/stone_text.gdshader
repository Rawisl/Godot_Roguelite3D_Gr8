shader_type canvas_item;

// Carved stone look for big text: stone grain, cracks that break the letters, a lit top edge
// and a dark bottom edge. Put it on a Label, or on a SubViewportContainer that shows text, as its
// material; only for titles and big buttons on a dark background.

uniform vec3 stone_light : source_color = vec3(0.86, 0.80, 0.68);
uniform vec3 stone_dark : source_color = vec3(0.46, 0.41, 0.34);
// Optional photo of stone. When set it replaces the made-up grain.
uniform sampler2D stone_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_stone_texture = false;
uniform float texture_scale = 0.004;
uniform float grain_scale = 0.06;
uniform float crack_scale = 0.045;
uniform float crack_width = 0.05;
// How much a crack eats into the letter: 0 keeps it whole, 1 cuts right through.
uniform float crack_cut : hint_range(0.0, 1.0) = 0.75;
uniform float bevel_pixels = 1.5;
uniform float bevel_strength : hint_range(0.0, 1.0) = 0.45;
// How much the drawn colour's brightness still shades the stone. Use it on pre-drawn text such
// as a SubViewport, so a dark outline stays a dark carved edge.
uniform float keep_shading : hint_range(0.0, 1.0) = 0.0;
// Only the part of the node above this UV height turns to stone; the rest is drawn unchanged.
// Lets one SubViewport carry a stone title over plain menu rows.
uniform float stone_until_v : hint_range(0.0, 1.0) = 1.0;
// How much lower that edge is at the right side than at the left, for text that is drawn at a slant.
uniform float stone_until_slope : hint_range(-1.0, 1.0) = 0.0;

varying vec2 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash2(i).x;
	float b = hash2(i + vec2(1.0, 0.0)).x;
	float c = hash2(i + vec2(0.0, 1.0)).x;
	float d = hash2(i + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		v += amp * noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

// Distance to the nearest edge between Voronoi cells, which reads as a crack line.
float crack_edge(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g);
			float d = length(g + o - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return d2 - d1;
}

void fragment() {
	float glyph = COLOR.a;
	float shade = mix(1.0, clamp(dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)) * 1.3, 0.0, 1.0), keep_shading);
	vec3 stone;
	if (use_stone_texture) {
		stone = texture(stone_texture, pos * texture_scale).rgb;
	} else {
		float g = fbm(pos * grain_scale);
		stone = mix(stone_dark, stone_light, smoothstep(0.25, 0.75, g));
		stone *= 0.9 + 0.2 * noise(pos * grain_scale * 8.0);
	}
	// Wobble the crack lines so they look broken rather than straight.
	vec2 cp = pos * crack_scale + vec2(fbm(pos * 0.03), fbm(pos * 0.03 + 7.0)) * 0.8;
	float edge = crack_edge(cp);
	float crack = 1.0 - smoothstep(crack_width * 0.4, crack_width, edge);
	// Lit from above: compare coverage with the pixel above and below in the glyph atlas.
	vec2 step_uv = vec2(0.0, TEXTURE_PIXEL_SIZE.y * bevel_pixels);
	float above = texture(TEXTURE, UV - step_uv).a;
	float below = texture(TEXTURE, UV + step_uv).a;
	stone += (glyph - above) * bevel_strength;
	stone -= (glyph - below) * bevel_strength * 0.8;
	stone *= 1.0 - crack * 0.85;
	stone *= shade;
	vec4 carved = vec4(stone, glyph * (1.0 - crack * crack_cut));
	COLOR = UV.y <= stone_until_v + stone_until_slope * UV.x ? carved : COLOR;
}
