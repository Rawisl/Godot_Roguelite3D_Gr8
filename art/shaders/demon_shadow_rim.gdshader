shader_type spatial;
// Solid shadow: near black, with a violet light along its outline. Hands and scraps of the Shadow Dragon.
render_mode unshaded, shadows_disabled, fog_disabled;

uniform vec4 body_color : source_color = vec4(0.03, 0.02, 0.07, 1.0);
uniform vec4 rim_color : source_color = vec4(0.5, 0.22, 0.95, 1.0);
uniform float rim_power : hint_range(0.5, 6.0) = 2.0;

void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), rim_power);
	ALBEDO = mix(body_color.rgb, rim_color.rgb, rim);
}
