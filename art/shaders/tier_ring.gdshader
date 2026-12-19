shader_type canvas_item;
// Ring of a card's rarity tier, drawn under a plain skill icon (one without its own ring). The icon's
// band is transparent, so the ring shows there and any art that reaches into the band stays on top.
// Its size follows the icon: the band is a share of the icon's half size, so a small HUD slot and a
// large reward card get the same proportions.
// Round icons get a round ring; an icon whose corner area is filled (the square tower cards) gets a
// rounded square frame. The ring is one unbroken band, shaded like a raised rim: lit from the top
// right, darker at the bottom, a bright crest across the band, a shadow it casts on the art inside
// and a soft drop shadow under it.

uniform vec4 tier_c : source_color = vec4(0.247, 0.525, 0.910, 1.0);
uniform vec4 tier_b : source_color = vec4(0.604, 0.333, 0.847, 1.0);
uniform vec4 tier_a : source_color = vec4(0.906, 0.710, 0.173, 1.0);
uniform vec4 tier_s : source_color = vec4(0.941, 0.478, 0.133, 1.0);
uniform int tier = 0;
// Inner edge of the round band, as a share of the icon's half size; it sits a little under the
// icon's soft edge so no gap shows. The outer edge stops short of the rect to leave room for the
// drop shadow.
uniform float inner_radius = 0.772;
uniform float outer_radius = 0.955;
// Light from the top right: the side facing it brightens up to light_gain.
uniform float light_gain = 1.3;
uniform vec2 light_dir = vec2(0.6, -0.8);
// Top to bottom gradient over the whole ring: brightness at the top and at the bottom.
uniform float top_gain = 1.15;
uniform float bottom_gain = 0.72;
// Across the band: dark at the inner edge, a bright crest at crest_at, a slightly darker outer lip.
uniform float inner_shade = 0.6;
uniform float crest_gain = 1.25;
uniform float crest_at = 0.55;
uniform float lip_shade = 0.85;
// Shadow the ring casts on the art just inside it: strength and width (share of the half size).
uniform float cast_strength = 0.45;
uniform float cast_width = 0.07;
// Drop shadow under the ring: colour, offset and softness (shares of the half size).
uniform vec4 shadow_color : source_color = vec4(0.0, 0.0, 0.0, 0.45);
uniform vec2 shadow_offset = vec2(0.0, 0.03);
uniform float shadow_soft = 0.03;
// Square frame: band width and outer corner radius, shares of the half size.
uniform float square_band = 0.225;
uniform float square_corner = 0.2;
// 1 turns the whole icon, ring and art, to black and white (a card the account does not own).
uniform float grey : hint_range(0.0, 1.0) = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec4 tier_color() {
	if (tier == 1) return tier_b;
	if (tier == 2) return tier_a;
	if (tier == 3) return tier_s;
	return tier_c;
}

float round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Signed distance to the ring's outer edge.
float outer_edge(vec2 p, bool square) {
	if (square) {
		return round_box(p, vec2(outer_radius), square_corner * outer_radius);
	}
	return length(p) - outer_radius;
}

// Signed distance to the ring's inner edge (negative over the art).
float inner_edge(vec2 p, bool square) {
	if (square) {
		float inner = 1.0 - square_band;
		return round_box(p, vec2(inner), max(square_corner - square_band, 0.02));
	}
	return length(p) - inner_radius;
}

vec4 over(vec4 top, vec4 bottom) {
	float a = top.a + bottom.a * (1.0 - top.a);
	vec3 rgb = a > 0.0 ? (top.rgb * top.a + bottom.rgb * bottom.a * (1.0 - top.a)) / a : vec3(0.0);
	return vec4(rgb, a);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 p = UV * 2.0 - 1.0;
	float aa = max(fwidth(p.x), 0.0005) * 1.2;
	bool square = texture(TEXTURE, vec2(0.15)).a > 0.5;
	float d_out = outer_edge(p, square);
	float d_in = inner_edge(p, square);
	float band = (1.0 - smoothstep(-aa, aa, d_out)) * smoothstep(-aa, aa, d_in);

	vec4 base = tier_color();
	float lit = clamp(dot(normalize(p + vec2(0.0001)), normalize(light_dir)), 0.0, 1.0);
	vec3 col = base.rgb * mix(1.0, light_gain, lit);
	col *= mix(top_gain, bottom_gain, clamp(UV.y, 0.0, 1.0));
	// Across the band: 0 at the inner edge, 1 at the outer edge.
	float across = clamp(d_in / max(d_in - d_out, 0.001), 0.0, 1.0);
	float shape = across < crest_at
		? mix(inner_shade, crest_gain, smoothstep(0.0, crest_at, across))
		: mix(crest_gain, lip_shade, smoothstep(crest_at, 1.0, across));
	vec4 ring = vec4(clamp(col * shape, 0.0, 1.0), base.a * band);

	// The art just inside the ring sits in its shadow.
	float cast = smoothstep(-cast_width, 0.0, d_in) * step(d_in, 0.0) * cast_strength;
	vec4 art = vec4(tex.rgb * (1.0 - cast), tex.a);

	// Drop shadow: the ring's outline moved by the offset and softened, under everything.
	float shadow_d = outer_edge(p - shadow_offset, square);
	vec4 shadow = vec4(shadow_color.rgb, (1.0 - smoothstep(-shadow_soft, shadow_soft, shadow_d)) * shadow_color.a);

	COLOR = over(art, over(ring, shadow)) * tint;
	COLOR.rgb = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722))), grey);
}
