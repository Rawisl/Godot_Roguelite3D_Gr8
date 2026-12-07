shader_type canvas_item;
// The world behind the revive pick, drained of colour and darkened towards the edges while the
// commander is down.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float grey : hint_range(0.0, 1.0) = 0.85;
uniform float brightness : hint_range(0.0, 1.0) = 0.55;
uniform vec4 edge_color : source_color = vec4(0.04, 0.016, 0.024, 0.85);

void fragment() {
	vec3 col = texture(screen_texture, SCREEN_UV).rgb;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(luma), grey) * brightness;
	float edge = smoothstep(0.25, 0.75, distance(UV, vec2(0.5)));
	COLOR = vec4(mix(col, edge_color.rgb, edge * edge_color.a), 1.0);
}
