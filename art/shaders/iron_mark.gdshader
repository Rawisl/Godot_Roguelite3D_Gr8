shader_type spatial;
// A sign of the Chained Dragon on the ground: rings with corners one in the other, on a 1 x 1 quad. Where a stake will
// come down, whom a chain holds. Set `flare` as its moment comes and `broken` as it goes.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 ring_color : source_color = vec4(1.0, 0.6, 0.2, 0.95);
uniform vec4 flare_color : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform vec4 fill_color : source_color = vec4(0.1, 0.05, 0.04, 0.4);
uniform vec4 rim_color : source_color = vec4(0.1, 0.05, 0.04, 0.0);
uniform float rings = 2.0;
uniform float corners = 6.0;
uniform float ring_width : hint_range(0.01, 0.4) = 0.11;
uniform float spin = 0.5;
// Teeth round the outer ring.
uniform float teeth : hint_range(0.0, 0.3) = 0.0;
// Set by the script, 0 to 1.
uniform float flare = 0.0;
uniform float broken = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float turn = atan(p.y, p.x) + TIME * spin;
	float r = length(p);
	float slice = 6.2831853 / corners;
	// Straight between its corners.
	float poly = r * cos(mod(turn, slice) - slice * 0.5) / cos(slice * 0.5);
	poly += teeth * step(0.5, fract(turn / slice * 2.0)) * smoothstep(0.6, 0.8, r);
	float crack = step(broken * 0.9, fract(sin(floor(turn / slice * 3.0) * 71.3) * 437.5));
	float band = poly * rings;
	float place = fract(band);
	float ring = step(poly, 0.97) * smoothstep(1.0 - ring_width * rings - 0.04, 1.0 - ring_width * rings, place) * crack;
	vec4 color = fill_color * vec4(1.0, 1.0, 1.0, step(poly, 0.97));
	color = mix(color, rim_color, smoothstep(0.75, 0.97, poly) * step(poly, 1.0) * rim_color.a);
	color = mix(color, mix(ring_color, flare_color, flare), ring);
	color.rgb = mix(color.rgb, flare_color.rgb, flare * 0.35 * step(poly, 0.97));
	color.a = mix(color.a, max(color.a, 0.75), flare * step(poly, 0.97) * 0.6);
	ALBEDO = color.rgb;
	ALPHA = color.a * (1.0 - broken);
}
