shader_type canvas_item;
// Laid over a reward card the gold cannot pay: what is already drawn under it (the card and all its
// parts) turns black and white by its own brightness, inside the card's rounded corners. A
// BackBufferCopy right before it refreshes the screen copy, so each card reads its own pixels.

uniform sampler2D screen : hint_screen_texture, filter_linear;
// 1 = fully black and white.
uniform float amount = 1.0;
// Brightness weights of red, green and blue.
uniform vec3 weights = vec3(0.2126, 0.7152, 0.0722);
// The card's size and corner radius in its own pixels, set by the card.
uniform vec2 rect_size = vec2(340.0, 440.0);
uniform float corner_radius = 12.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec4 under = texture(screen, SCREEN_UV);
	float grey = dot(under.rgb, weights);
	vec2 half_size = rect_size * 0.5;
	vec2 q = abs(local - half_size) - half_size + vec2(corner_radius);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner_radius;
	float inside = 1.0 - smoothstep(-0.5, 0.5, d);
	COLOR = vec4(vec3(grey), amount * inside);
}
