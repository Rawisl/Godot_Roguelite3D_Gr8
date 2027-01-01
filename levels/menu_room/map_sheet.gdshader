shader_type spatial;
render_mode unshaded;

// The play map on the bar. The room's light on it is baked into a picture, so the sheet needs no lit shader of its own:
// each kind of those holds the web boot for seconds. The picture holds the root of the light, over LIGHT_MAX.
const float LIGHT_MAX = 4.0;

uniform sampler2D picture : source_color, repeat_disable, filter_linear;
uniform sampler2D light : repeat_disable, filter_linear;
// Share of the sheet between the rolls, from its middle.
uniform float shown : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 at = vec2((UV.x - 0.5) * shown + 0.5, UV.y);
	vec4 ink = texture(picture, at);
	if (ink.a < 0.5) {
		discard;
	}
	vec3 lit = texture(light, at).rgb;
	ALBEDO = ink.rgb * lit * lit * LIGHT_MAX;
}
