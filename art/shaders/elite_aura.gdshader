shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Elite aura: an open column around the unit, bright at the feet and fading upward, with
// flame tongues that climb. Additive, so it reads over grass and over the straggler outline.
uniform vec4 aura_color : source_color = vec4(0.62, 0.28, 1.0, 1.0);
uniform float column_height = 1.8;
uniform float strength = 0.85;
uniform float tongue_count = 7.0;
uniform float rise_speed = 1.1;
uniform float sway_speed = 2.4;
uniform float rim_power = 1.4;

varying float height01;

void vertex() {
	height01 = clamp(VERTEX.y / column_height + 0.5, 0.0, 1.0);
}

void fragment() {
	float fade = pow(1.0 - height01, 1.8);
	float tongues = 0.55 + 0.45 * sin(UV.x * 6.2831 * tongue_count + TIME * sway_speed + height01 * 5.0);
	float climb = 0.6 + 0.4 * sin((height01 - TIME * rise_speed) * 14.0 + UV.x * 18.0);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), rim_power);
	ALBEDO = aura_color.rgb;
	ALPHA = clamp(fade * tongues * climb * (0.3 + 0.7 * rim) * strength * aura_color.a, 0.0, 1.0);
}
