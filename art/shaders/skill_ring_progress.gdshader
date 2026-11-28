shader_type canvas_item;
// Three arcs that sit on the ring of a skill icon and fill one after another like progress bars.
// Laid over the icon rect: the geometry is in units of half the rect side, measured on the 256 px
// skill icons. Each arc has a base colour, a thin dark outline and a thin outer light outline.

uniform float ring_center = 0.881;
uniform float ring_width = 0.168;
// Width of the three gaps between the arcs, in degrees; they are centred at 30, 150 and 270.
uniform float gap_deg = 10.0;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 outer_outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Thickness of each outline layer, in the same units as ring_width.
uniform float outline_width = 0.02;
// Soft glow of the fill colour around the filled parts of the arcs.
uniform float glow_strength : hint_range(0.0, 1.0) = 0.35;
uniform float glow_width = 0.05;
uniform vec4 fill_color : source_color = vec4(0.909, 0.314, 0.102, 1.0);
// 0..1 for all three arcs: arc k is full once progress reaches (k + 1) / 3.
uniform float progress : hint_range(0.0, 1.0) = 0.0;

vec4 over(vec4 src, vec4 dst) {
	float a = src.a + dst.a * (1.0 - src.a);
	vec3 rgb = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(a, 0.00001);
	return vec4(rgb, a);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	// Screen angle: 0 is right, grows clockwise because UV y points down.
	float ang = degrees(atan(p.y, p.x));
	float span = 120.0 - gap_deg;
	float dist = 1000.0;
	float filled = 0.0;
	for (int k = 0; k < 3; k++) {
		float start = -90.0 + 120.0 * float(k) + gap_deg * 0.5;
		float rel = mod(ang - start, 360.0);
		float off = mod(rel - span * 0.5 + 180.0, 360.0) - 180.0;
		float da = radians(abs(off) - span * 0.5) * r;
		float dr = abs(r - ring_center) - ring_width * 0.5;
		float d = length(max(vec2(dr, da), 0.0)) + min(max(dr, da), 0.0);
		if (d < dist) {
			dist = d;
			float arc_progress = clamp(progress * 3.0 - float(k), 0.0, 1.0);
			filled = step(rel, arc_progress * span + 0.001) * step(0.001, arc_progress);
		}
	}
	float px = max(fwidth(r), 0.0001);
	float a_base = 1.0 - smoothstep(0.0, px, dist);
	float a_mid = 1.0 - smoothstep(outline_width, outline_width + px, dist);
	float a_out = 1.0 - smoothstep(2.0 * outline_width, 2.0 * outline_width + px, dist);
	float glow = glow_strength * filled * (1.0 - smoothstep(0.0, glow_width, max(dist, 0.0)));
	vec4 c = vec4(fill_color.rgb, glow);
	c = over(vec4(outer_outline_color.rgb, outer_outline_color.a * a_out), c);
	c = over(vec4(outline_color.rgb, outline_color.a * a_mid), c);
	vec4 inner = mix(base_color, fill_color, filled);
	c = over(vec4(inner.rgb, inner.a * a_base), c);
	COLOR = c;
}
