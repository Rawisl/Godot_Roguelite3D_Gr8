shader_type canvas_item;
// The beginner run's light: the screen dims but for a few shapes, and a gold line glows along their
// edges. A shape is a run of points in the control's pixels, grown by a rounding: one point makes a
// circle, four a rounded box, more any outline.
const int MAX_POINTS = 96;
const int MAX_SHAPES = 8;
uniform vec2 points[MAX_POINTS];
// First point, number of points, rounding in pixels, 1.0 when the edge glows.
uniform vec4 shapes[MAX_SHAPES];
uniform int shape_count = 0;
uniform vec2 size = vec2(1920.0, 1080.0);
uniform vec4 dim : source_color = vec4(0.05, 0.06, 0.075, 0.74);
uniform bool highlight_only = false;
uniform vec4 line_color : source_color = vec4(1.0, 0.784, 0.239, 1.0);
uniform float line_width = 3.0;
uniform float glow_width = 9.0;
uniform float feather = 4.0;
// 0..1: the dim fades with it, and the shapes close in from this many pixels further out.
uniform float strength = 0.0;
uniform float close_in = 60.0;

float distance_to(vec2 p, int first, int count) {
	float nearest = 1e12;
	float side = 1.0;
	int j = count - 1;
	for (int i = 0; i < count; i++) {
		vec2 a = points[first + i];
		vec2 b = points[first + j];
		vec2 edge = b - a;
		vec2 to = p - a;
		vec2 off = to - edge * clamp(dot(to, edge) / max(dot(edge, edge), 0.0001), 0.0, 1.0);
		nearest = min(nearest, dot(off, off));
		bvec3 cross_test = bvec3(p.y >= a.y, p.y < b.y, edge.x * to.y > edge.y * to.x);
		if (all(cross_test) || all(not(cross_test))) {
			side = -side;
		}
		j = i;
	}
	return side * sqrt(nearest);
}

void fragment() {
	if (strength <= 0.0) {
		discard;
	}
	vec2 p = UV * size;
	float outside = 1e6;
	float line = 0.0;
	for (int i = 0; i < shape_count; i++) {
		vec4 shape = shapes[i];
		float d = distance_to(p, int(shape.x), int(shape.y)) - shape.z - (1.0 - strength) * close_in;
		outside = min(outside, d);
		if (shape.w > 0.5) {
			float core = 1.0 - smoothstep(line_width * 0.5, line_width * 0.5 + 1.5, abs(d));
			line = max(line, max(core, 0.45 * exp(-abs(d) / glow_width)));
		}
	}
	float dark = highlight_only ? 0.0 : dim.a * strength * smoothstep(0.0, feather, outside);
	float glow = line * strength * line_color.a;
	float alpha = dark + glow * (1.0 - dark);
	COLOR = vec4(mix(dim.rgb, line_color.rgb, alpha > 0.0 ? glow / max(alpha, 0.0001) : 0.0), alpha);
}
