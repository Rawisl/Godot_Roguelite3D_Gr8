shader_type spatial;
// The ice that lies over a frozen enemy (material_overlay on every mesh of the unit): a pale blue wash with a
// brighter rim where the surface turns away from the camera, and a slow glint so it does not read as a flat
// colour. `amount` fades it in and out; it never changes the shape of the unit.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 ice_color : source_color = vec4(0.55, 0.82, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float wash : hint_range(0.0, 1.0) = 0.4;
uniform float rim_power = 2.4;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.7;
uniform float glint_speed = 1.6;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	float glint = 0.5 + 0.5 * sin(TIME * glint_speed + VERTEX.y * 6.0);
	vec3 colour = mix(ice_color.rgb, rim_color.rgb, rim * rim_strength + glint * 0.12);
	ALBEDO = colour;
	ALPHA = clamp((wash + rim * rim_strength) * amount, 0.0, 0.95);
}
