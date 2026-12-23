shader_type spatial;
// Glowing cracks on the floor round a point (the Aftershock card): a few jagged cracks run out from the
// centre to `reveal` of the quad's radius, thinning towards their ends, with a hot spot in the middle.
// Laid on a flat quad; `fade` dims it out. Added to what is behind.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 crack_color : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float reveal = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
uniform int cracks = 7;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float line = 0.0;
	for (int i = 0; i < cracks; i++) {
		float fi = float(i);
		float angle = (fi + fract(seed * 7.13 + fi * 0.61) * 0.6) / float(cracks) * TAU;
		float wobble = sin(r * 13.0 + fi * 2.7 + seed * 5.0) * 0.12 + sin(r * 31.0 + fi) * 0.05;
		float da = abs(mod(a - angle - wobble + PI, TAU) - PI) * r;
		float width = 0.012 + 0.03 * (1.0 - r);
		float reach = 0.7 + 0.3 * fract(seed * 3.1 + fi * 0.77);
		line = max(line, (1.0 - smoothstep(width * 0.5, width, da)) * (1.0 - smoothstep(reach - 0.1, reach, r)));
	}
	float shown = 1.0 - smoothstep(reveal - 0.05, reveal, r);
	float core = exp(-r * r * 40.0);
	vec3 colour = crack_color.rgb * (line * 1.4 + core) + vec3(1.0) * core * 0.4;
	ALBEDO = clamp(colour * shown * fade, vec3(0.0), vec3(3.0));
}
