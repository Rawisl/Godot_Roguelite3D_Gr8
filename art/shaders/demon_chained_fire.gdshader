shader_type spatial;
// Two thin chains that lie red hot under the fire the Chained Dragon's breath leaves. Drawn over a DemonPool's 1 x 1
// plane, which is scaled to the strip: the links keep their size whatever its length.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 link_color : source_color = vec4(1.0, 0.55, 0.16, 0.85);
// Metres: length of a link, half its width, and how thick its iron is drawn.
uniform float link_length = 0.5;
uniform float link_half = 0.12;
uniform float line_width = 0.05;
// Where the two chains lie, as a share of the strip's width off its middle.
uniform float apart : hint_range(0.0, 0.5) = 0.22;

varying vec2 at;
varying vec2 size;

void vertex() {
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX.xz * size;
}

void fragment() {
	float off = abs(at.x) - size.x * apart + 0.08 * sin(at.y * 1.7 + sign(at.x));
	float share = at.y / link_length;
	float along = (fract(share) - 0.5) * link_length;
	float half_long = link_length * 0.55;
	// Every other link lies on its edge.
	float flat_link = abs(length(vec2(off / link_half, along / half_long)) - 1.0) * link_half;
	float edge_link = max(abs(off), (abs(along) - half_long) * 2.0);
	float gap = mod(floor(share), 2.0) < 0.5 ? flat_link : edge_link;
	float ends = smoothstep(0.0, 0.4, size.y * 0.5 - abs(at.y));
	ALBEDO = link_color.rgb;
	ALPHA = (1.0 - smoothstep(line_width * 0.5, line_width, gap)) * ends * link_color.a;
}
