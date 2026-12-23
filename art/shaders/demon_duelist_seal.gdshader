shader_type spatial;
// The seal of the backstep on the ground: two bands of runes turning against each other between thin rings, and a star of
// eight points. It draws itself while it arms, stands dim, and lights up from the middle to its points once it is stepped
// on. Laid on a 1 x 1 plane scaled to its reach.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 rim_color : source_color = vec4(0.75, 0.2, 1.0, 0.8);
uniform vec4 fill_color : source_color = vec4(0.3, 0.03, 0.5, 0.22);
// What the signs turn to as the fuse burns.
uniform vec4 lit_color : source_color = vec4(0.96, 0.86, 1.0, 1.0);
uniform float ring_width : hint_range(0.002, 0.1) = 0.012;
uniform float runes = 24.0;
// Set by the script: 0 to 1 while it draws itself, and while its fuse burns; radians the signs have turned.
uniform float drawn = 1.0;
uniform float lit = 0.0;
uniform float turn = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ring(float r, float at) {
	return 1.0 - smoothstep(ring_width * 0.5, ring_width, abs(r - at));
}

// A made-up letter in a cell from 0 to 1: strokes picked by chance out of a small grid.
float rune(vec2 p, float id) {
	if (p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0) {
		return 0.0;
	}
	float stroke = 0.09;
	float mark = (1.0 - smoothstep(stroke * 0.6, stroke, abs(p.x - 0.5))) * step(hash(vec2(id, 1.0)), 0.75);
	for (int i = 0; i < 3; i++) {
		float high = 0.15 + 0.35 * float(i);
		float lean = (hash(vec2(id, 5.0 + float(i))) - 0.5) * 1.2;
		float half_side = hash(vec2(id, 9.0 + float(i))) > 0.5 ? step(0.45, p.x) : step(p.x, 0.55);
		float line = 1.0 - smoothstep(stroke * 0.6, stroke, abs(p.y - high - (p.x - 0.5) * lean));
		mark = max(mark, line * half_side * step(0.15, p.x) * step(p.x, 0.85) * step(hash(vec2(id, 20.0 + float(i))), 0.7));
	}
	return mark;
}

float band(float r, float around, float from, float wide, float count, float id) {
	float cell = around * count;
	return rune(vec2((fract(cell) - 0.12) / 0.76, (r - from) / wide), floor(cell) + id);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	float marks = max(max(ring(r, 0.97), ring(r, 0.84)), max(ring(r, 0.6), ring(r, 0.47)));
	marks *= step(fract(a + 0.5), drawn);
	float letters = band(r, fract(a + turn * 0.16), 0.865, 0.085, runes, 0.0);
	letters = max(letters, band(r, fract(a - turn * 0.22), 0.49, 0.09, runes * 0.5, 60.0));
	letters *= step(fract(a + 0.5), drawn);
	// Eight rays from the inner ring to the points where the crystal will come, each a thin blade.
	float eighth = 6.2831853 / 8.0;
	float leaf = mod(a * 6.2831853 + eighth * 0.5 + 1.5707963, eighth) - eighth * 0.5;
	float along = r * cos(leaf);
	float aside = abs(r * sin(leaf));
	float ray = (1.0 - smoothstep(0.6, 1.0, aside / max(0.03 * (0.76 - along) / 0.7, 0.001))) * step(0.1, along) * step(along, 0.76) * drawn;
	float point_gap = length(vec2(along - 0.72, aside));
	float points = max(1.0 - smoothstep(0.012, 0.02, abs(point_gap - 0.055)), (1.0 - smoothstep(0.0, 0.05, point_gap)) * lit);
	float mark = max(max(marks, letters), max(ray, points * drawn));
	// The light runs outward as the fuse burns.
	float light = lit * smoothstep(-0.1, 0.1, lit * 1.4 - r);
	float breath = 0.75 + 0.25 * sin(turn * 5.0);
	vec4 c = mix(fill_color * vec4(1.0, 1.0, 1.0, 1.0 + lit * 0.8), rim_color * vec4(vec3(breath), 1.0), mark);
	c.rgb = mix(c.rgb, lit_color.rgb, mark * light);
	c.a = mix(c.a, 1.0, mark * light);
	ALBEDO = c.rgb;
	ALPHA = c.a * (1.0 - smoothstep(0.98, 1.0, r)) * mix(0.4, 1.0, drawn);
}
