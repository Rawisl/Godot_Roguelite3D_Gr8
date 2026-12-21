shader_type spatial;
// The low curtain of light Eclipse stands on its ring: an open cylinder one unit wide in radius, scaled by
// the effect to the ring's radius, so the ring shows behind enemies as well as on the ground. It is
// brightest at its foot and fades up to nothing at the top. `fade` dims it; game_time comes from the effect.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_add;

uniform vec4 light_color : source_color = vec4(0.96, 0.74, 0.27, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.75, 1.0);
// Height of the cylinder mesh, in metres, so the fade runs from its foot to its top.
uniform float curtain_height = 0.6;
uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float game_time = 0.0;
// 1 lets the light shimmer, 0 keeps it still (Reduce flashing).
uniform float flicker = 1.0;

varying float up;

void vertex() {
	up = clamp((VERTEX.y + curtain_height * 0.5) / curtain_height, 0.0, 1.0);
}

void fragment() {
	float rise = pow(1.0 - up, 1.6);
	float shimmer = 1.0 + 0.1 * sin(game_time * 14.0 + UV.x * 40.0) * flicker;
	vec3 colour = mix(light_color.rgb, core_color.rgb, rise * rise) * shimmer;
	ALBEDO = colour * rise * strength * fade;
	ALPHA = 1.0;
}
