shader_type spatial;
// The giant hand that takes the dark point (DemonHand). Its colours are in the corners of the mesh, their alpha says how
// much of the fire inside shows through the cracks there; armour and claws have none. No light of the map falls on it: it
// is as dark as what it comes out of, drawn by a few dull red lines: its outline, the worn edges of the armour, the claws.
// Only its own fire is bright. It is drawn
// after the dark of the map, which would put out whatever stands above the lit ground.
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D cracks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 fire : source_color = vec4(1.0, 0.24, 0.05, 1.0);
uniform vec4 fire_core : source_color = vec4(1.0, 0.82, 0.42, 1.0);
uniform vec4 rim : source_color = vec4(0.75, 0.08, 0.05, 1.0);
// 0 a cold hand, 1 as it comes, 2 as it crushes.
uniform float heat = 1.0;
// Of the hide and the armour.
uniform float brightness = 0.2;
uniform float rim_strength = 0.6;
// Of the worn edges and the claws.
uniform vec4 worn : source_color = vec4(0.62, 0.2, 0.17, 1.0);
uniform float worn_strength = 0.75;
// Where it is lost in the dark: a point of the world, and the metres from it at which that begins and is done. 0 for never.
uniform vec3 lit_from;
uniform vec2 lost = vec2(0.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 skin = pow(COLOR.rgb, vec3(1.0 / 2.2)) * brightness * (0.55 + 0.45 * up.y);
	// The edges of the plates and the ends of the claws are the light corners of the mesh.
	float edge = smoothstep(0.1, 0.45, COLOR.g);
	float glow = COLOR.a * heat;
	vec2 torn = texture(cracks, UV).rg;
	float line = torn.r * smoothstep(0.05, 0.45, glow);
	float halo = torn.g * glow;
	float side = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 color = skin * (1.0 - line) + rim.rgb * side * rim_strength + worn.rgb * edge * worn_strength * (0.6 + 0.4 * up.y);
	color += fire.rgb * halo * 0.3 + mix(fire.rgb, fire_core.rgb, line * min(glow, 1.0)) * line * (0.7 + 0.8 * glow);
	float shown = lost.y > 0.0 ? 1.0 - smoothstep(lost.x, lost.y, length(lit_from - place)) : 1.0;
	ALBEDO = color * shown;
	ALPHA = clamp(shown * 6.0, 0.0, 1.0);
}
