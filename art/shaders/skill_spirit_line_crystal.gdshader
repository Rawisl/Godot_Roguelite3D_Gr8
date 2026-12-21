shader_type spatial;
// The stone and crystal parts of a Spirit Line pylon (its foot, the rune core on top and the small pieces that
// fly in and lock on): flat facets, each its own tone, with a lit rim. INSTANCE_CUSTOM.x is how much a piece
// glows of itself (0 stone, 1 the core). `flash` lights them as the pylons join or energy passes, `fade` dims
// them.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_opaque;

uniform vec4 body_color : source_color = vec4(0.05, 0.14, 0.32, 1.0);
uniform vec4 light_color : source_color = vec4(0.2, 0.75, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float facet = abs(dot(face, normalize(vec3(0.35, 0.8, 0.5))));
	float rim = pow(1.0 - abs(dot(face, normalize(VIEW))), 2.0);
	vec3 col = mix(body_color.rgb, light_color.rgb, clamp(facet * 0.45 + v_custom.x * 0.7 + rim * 0.5, 0.0, 1.0));
	col = mix(col, core_color.rgb, clamp(v_custom.x * facet * 0.6 + flash, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = fade;
}
