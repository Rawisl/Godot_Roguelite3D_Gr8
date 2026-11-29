shader_type canvas_item;
// Clips a texture to a circle with an anti-aliased edge and draws a ring around it.
// Used for the recipe hint icons on reward cards.

uniform vec4 ring_color : source_color = vec4(0.949, 0.9373, 0.902, 1.0);
// Ring thickness as a fraction of the radius.
uniform float ring_width : hint_range(0.0, 0.5) = 0.08;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float aa = max(fwidth(r), 0.0001);
	float inside = 1.0 - smoothstep(1.0 - aa, 1.0, r);
	float ring = smoothstep(1.0 - ring_width - aa, 1.0 - ring_width, r);
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(mix(tex.rgb, ring_color.rgb, ring * ring_color.a), mix(tex.a, 1.0, ring * ring_color.a) * inside);
}
