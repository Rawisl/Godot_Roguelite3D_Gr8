shader_type canvas_item;
// Flips a 2D card around its vertical axis with perspective, so it reads as a real card with
// thickness instead of a sheet squashed flat. The front and back come in as textures (rendered by
// SubViewports); the shader works out, for each pixel of the rect, which point of the turned card
// it shows. The rect must be larger than the card to leave room for the near edge and the shadow.

uniform sampler2D front_texture : filter_linear_mipmap;
uniform sampler2D back_texture : filter_linear_mipmap;
// Card size in pixels and the size of this rect, also in pixels.
uniform vec2 card_size = vec2(200.0, 280.0);
uniform vec2 rect_size = vec2(320.0, 400.0);
// Turn around the vertical axis in degrees: 0 shows the front, 180 the back.
uniform float angle = 0.0;
// Distance of the eye from the card, in card widths; smaller means stronger perspective.
uniform float eye_distance = 2.6;
// Thickness of the card in pixels, and the colour of its edge.
uniform float thickness = 7.0;
uniform vec4 edge_color : source_color = vec4(0.27, 0.17, 0.1, 1.0);
// 0 lies on the table, 1 is lifted: bigger, with the shadow further away and softer.
uniform float lift = 0.0;
uniform float lift_scale = 0.1;
uniform vec2 shadow_offset = vec2(10.0, 16.0);
uniform float shadow_alpha = 0.45;
// Corner radius in pixels.
uniform float corner = 12.0;
// Strength of the light sweeping across the face as it turns.
uniform float sheen = 0.35;

// Where the screen point p (pixels from the rect centre) lands on the card plane pushed out by
// `offset` pixels along its normal. Returns the card UV; outside 0..1 means the plane misses p.
vec2 card_uv(vec2 p, float offset) {
	float a = radians(angle);
	float s = sin(a);
	float c = cos(a);
	float d = eye_distance * card_size.x;
	float scale = 1.0 + lift * lift_scale;
	p /= scale;
	float x = (p.x * d + p.x * offset * c - d * offset * s) / (d * c + p.x * s);
	float z = -x * s + offset * c;
	float y = p.y * (d + z) / d;
	return vec2(x, y) / card_size + 0.5;
}

// 1 inside the rounded card shape, 0 outside, with a one-pixel soft edge.
float inside(vec2 uv) {
	vec2 q = abs(uv - 0.5) * card_size - (card_size * 0.5 - corner);
	float dist = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	return clamp(0.5 - dist, 0.0, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * rect_size;
	float c = cos(radians(angle));
	bool facing = c >= 0.0;

	// The face towards the eye, and the one behind it; what shows between them is the edge.
	vec2 near_uv = card_uv(p, facing ? -thickness * 0.5 : thickness * 0.5);
	vec2 far_uv = card_uv(p, facing ? thickness * 0.5 : -thickness * 0.5);
	float near_in = inside(near_uv);
	float far_in = inside(far_uv);

	vec4 face;
	if (facing) {
		face = texture(front_texture, near_uv);
	} else {
		face = texture(back_texture, vec2(1.0 - near_uv.x, near_uv.y));
	}
	// Turning away from the light darkens the face; a band of light sweeps across it.
	float turn = abs(c);
	float band = exp(-pow((near_uv.x - (1.0 - fract(angle / 180.0))) * 4.0, 2.0));
	face.rgb *= 0.7 + 0.3 * turn;
	face.rgb += sheen * band * (1.0 - turn * 0.6);

	vec4 edge = edge_color;
	edge.rgb *= 0.75 + 0.25 * (1.0 - turn);

	// Shadow on the table under the card, further and softer when lifted.
	vec2 shadow_uv = card_uv(p - shadow_offset * (0.4 + lift), 0.0);
	vec2 q = abs(shadow_uv - 0.5) * card_size - card_size * 0.5;
	float soft = 4.0 + 10.0 * lift;
	float shadow = shadow_alpha * (1.0 - smoothstep(-soft, soft, max(q.x, q.y))) * (1.0 - 0.4 * lift);

	vec4 color = vec4(0.0, 0.0, 0.0, shadow);
	color = mix(color, edge, far_in);
	color = mix(color, vec4(face.rgb, 1.0), near_in * face.a);
	COLOR = color;
}
