shader_type spatial;
// Ground the Chained Dragon's breath has scorched, on a DemonPool scaled to its strip: burnt brown and black, split by
// small cracks with embers in them, a dark red edge, bits of hot chain lying on it. It goes out from the inside: the
// embers first, the edge after them, the soot last.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform vec4 soot_color : source_color = vec4(0.1, 0.05, 0.04, 0.88);
uniform vec4 crack_color : source_color = vec4(1.0, 0.42, 0.1, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.78, 0.4, 1.0);
uniform vec4 edge_color : source_color = vec4(0.55, 0.12, 0.04, 0.95);
uniform vec4 link_color : source_color = vec4(1.0, 0.3, 0.06, 1.0);
// Metres.
uniform float cell = 0.75;
uniform float crack_width : hint_range(0.0, 0.3) = 0.055;
uniform float edge_width = 0.24;
uniform float link_long = 0.5;
// Set by the pool: seconds it still lies there.
uniform float seconds_left = 4.0;
uniform float cooling = 1.1;

varying vec2 at;
varying vec2 size;

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

void vertex() {
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX.xz * size;
}

// Metres to the border between two plates of burnt ground, and a number of the plate.
vec2 plates(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float first = 9.0;
	float second = 9.0;
	float own = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 n = vec2(float(x), float(y));
			vec2 h = hash2(i + n);
			float gap = length(n + h - f);
			if (gap < first) {
				second = first;
				first = gap;
				own = h.x;
			} else if (gap < second) {
				second = gap;
			}
		}
	}
	return vec2((second - first) * 0.5, own);
}

void fragment() {
	float calm = clamp(seconds_left / cooling, 0.0, 1.0);
	float embers = smoothstep(0.35, 1.0, calm);
	vec4 grain = texture(noise_texture, at * 0.31);
	float fine = texture(noise_texture, at * 0.9).a;
	float rough = (grain.r - 0.25) * 0.75 + (fine - 0.5) * 0.12;
	float depth = min(size.x * 0.5 - abs(at.x), size.y * 0.5 - abs(at.y)) - rough;
	if (depth < 0.0) {
		discard;
	}
	vec2 plate = plates(at / cell + (grain.rg - 0.5) * 0.7);
	float gap = plate.x * cell;
	float beat = 0.7 + 0.3 * sin(TIME * 2.6 + plate.y * 19.0);
	float wide = crack_width * mix(0.35, 1.5, grain.g);
	float crack = 1.0 - smoothstep(wide * 0.3, wide, gap);
	float warm = 1.0 - smoothstep(0.0, crack_width * 4.0, gap);
	vec4 color = vec4(soot_color.rgb * mix(0.45, 2.1, plate.y * 0.35 + fine * 0.65), soot_color.a);
	color.rgb = mix(color.rgb, crack_color.rgb, warm * 0.4 * embers * beat);
	color.rgb = mix(color.rgb, mix(crack_color.rgb, core_color.rgb, smoothstep(0.75, 1.0, beat) * 0.7), crack * embers * beat);
	float edge = 1.0 - smoothstep(0.0, edge_width, depth);
	color = mix(color, edge_color, edge * smoothstep(0.1, 0.6, calm));
	// Here and there a length of chain, three links of it.
	float row = floor(at.y / (link_long * 5.0));
	vec2 dice = hash2(vec2(row, 3.0));
	float along = at.y - (row + 0.5) * link_long * 5.0;
	float off = at.x - (dice.x - 0.5) * size.x * 0.6 - along * (dice.y - 0.5) * 0.9;
	float share = along / link_long;
	float z = (fract(share) - 0.5) * link_long;
	float flat_link = abs(length(vec2(off / 0.13, z / (link_long * 0.55))) - 1.0) * 0.13;
	float edge_link = max(abs(off), (abs(z) - link_long * 0.55) * 2.0);
	float link = mod(floor(share), 2.0) < 0.5 ? flat_link : edge_link;
	float shown = step(abs(share), 1.5) * (1.0 - smoothstep(0.028, 0.055, link));
	color = mix(color, vec4(mix(link_color.rgb * 0.3, link_color.rgb, embers), 1.0), shown);
	ALBEDO = color.rgb;
	ALPHA = color.a * smoothstep(0.0, 0.3, calm) * smoothstep(0.0, 0.35, depth + fine * 0.12);
}
