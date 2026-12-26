shader_type spatial;
// Disc on the floor under a pulling skill, on one flat plane:
// - a bold rim in the palette's colour, with a soft glow just outside it
// - a solid fill inside, darkest at the centre and clearer towards the rim, never clearer than
//   edge_alpha
// SkillAreaFx scales the plane to zoom it in and out and sets fade. Sizes are in metres; the plane
// is 2 x radius x outer_reach wide.
// Premultiplied alpha: the fill darkens the floor, the rim blends normally, the glow adds light.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha;

// The rim colours come from the skill palette at run time; these defaults are only for the editor.
uniform vec4 rim_color : source_color = vec4(0.79, 0.82, 0.85, 1.0);
uniform vec4 glow_color : source_color = vec4(0.54, 0.59, 0.65, 1.0);
// Fill colour at the centre and at the rim.
uniform vec4 centre_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// Radius of the outside of the rim, and how far the plane reaches past it (part of radius).
uniform float radius = 4.5;
uniform float outer_reach = 1.08;
// Rim width and glow in metres.
uniform float rim_width = 0.22;
uniform float glow_width = 0.15;
uniform float glow_alpha = 0.5;
// Fill opacity at the centre and next to the rim; fill_power above 1 keeps it dark further out.
uniform float centre_alpha = 1.0;
uniform float edge_alpha = 0.3;
uniform float fill_power = 1.0;
uniform float brightness = 1.3;
uniform float fade = 1.0;
// 1 normal, 0 when flashing is reduced: no extra brightness on the rim.
uniform float flicker = 1.0;

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

void fragment() {
	float r = length(local_xz);
	float aa = max(fwidth(r), 0.002);
	float inner = max(radius - rim_width, 0.0);

	float in_fill = 1.0 - smoothstep(inner - aa, inner, r);
	float t = pow(clamp(r / max(inner, 0.001), 0.0, 1.0), fill_power);
	float fill_a = mix(centre_alpha, edge_alpha, t) * in_fill;
	vec3 fill_rgb = mix(centre_color.rgb, edge_color.rgb, t);

	float rim_a = smoothstep(inner - aa, inner, r) * (1.0 - smoothstep(radius, radius + aa, r));
	float glow_a = exp(-max(r - radius, 0.0) / max(glow_width, 0.001)) * glow_alpha * step(radius, r);

	vec4 acc = vec4(fill_rgb * fill_a, fill_a);
	acc = vec4(rim_color.rgb * rim_a * mix(1.0, brightness, flicker), rim_a) + acc * (1.0 - rim_a);
	acc += vec4(glow_color.rgb * glow_a, glow_a * 0.7);
	acc *= fade * (1.0 - step(outer_reach * radius, r));
	ALBEDO = acc.rgb;
	ALPHA = clamp(acc.a, 0.0, 1.0);
}
