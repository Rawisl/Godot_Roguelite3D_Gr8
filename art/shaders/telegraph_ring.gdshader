shader_type spatial;
// Telegraph of a boss AoE: a thick red border with a dark outline, diagonal hatching inside so
// the area reads without relying on colour, a solid fill growing from the centre to the edge over
// the wind-up and a countdown arc just inside the border, so the hit time reads without sound.
// Depth test stays on so units and obstacles stand on top of the ground ring.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// danger and danger_fill in art/palette.md.
uniform vec4 danger_color : source_color = vec4(1.0, 0.176, 0.176, 1.0);
uniform vec4 outline_color : source_color = vec4(0.25, 0.0, 0.0, 1.0);
// Light so the countdown stands out from the red.
uniform vec4 arc_color : source_color = vec4(1.0, 0.92, 0.88, 0.95);
// Sizes are in metres. The plane must be at least 2 x (radius + outline_width) wide.
// Set per telegraph by TelegraphFxManager on the mesh's own material copy.
uniform float radius = 3.0;
uniform float border_width = 0.22;
uniform float outline_width = 0.07;
uniform float edge_softness = 0.03;
uniform float hatch_spacing = 0.45;
// Share of each stripe period that is drawn.
uniform float hatch_width = 0.35;
uniform float hatch_alpha = 0.45;
// How far the stripes lean toward outline_color.
uniform float hatch_darken = 0.55;
// Alpha of the area before the fill reaches it, and of the fill itself.
uniform float base_alpha = 0.12;
uniform float fill_alpha = 0.35;
// The countdown arc sits inside the border.
uniform float arc_width = 0.12;
uniform float arc_gap = 0.08;
// 0 ring around the mesh origin. 1 sector of half angle half_arc (radians) along local +Z from the
// origin, radius = reach. 2 box along local +Z from the origin, radius = length, box_width wide.
// The sector and the box fill outward from the origin and have no countdown arc.
uniform int shape = 0;
uniform float half_arc = 3.1415927;
uniform float box_width = 1.0;
// Ring only: the middle out to here is left clear, and the fill runs from its edge outward.
uniform float hole = 0.0;
// 0 at the start of the wind-up, 1 at the hit.
uniform float progress = 0.0;
// 0 to 1 over the last moment before the hit: the fill and the border brighten, once, without blinking.
uniform float last_call = 0.0;
uniform float last_call_boost = 0.35;
// 0 hidden, 1 shown. Fades out right after the hit.
uniform float fade = 1.0;

varying vec2 local_xz;

void vertex() {
	local_xz = VERTEX.xz;
}

float band(float d, float inner, float outer) {
	float a = smoothstep(inner - edge_softness, inner, d);
	float b = 1.0 - smoothstep(outer, outer + edge_softness, d);
	return a * b;
}

// Signed distance to the edge of the shape, negative inside.
float shape_sdf(vec2 p) {
	float r = length(p);
	if (shape == 1) {
		float ang = abs(atan(p.x, p.y));
		float side = (ang >= 1.5707963 + half_arc) ? r : r * sin(ang - half_arc);
		return max(r - radius, side);
	}
	if (shape == 2) {
		return max(max(-p.y, p.y - radius), abs(p.x) - box_width * 0.5);
	}
	return hole > 0.0 ? max(r - radius, hole - r) : r - radius;
}

void fragment() {
	// Every shape goes through the ring's bands as an equivalent radius: radius at the edge.
	float r = shape_sdf(local_xz) + radius;
	// How far the fill has to travel: from the centre for the ring and the sector, along the box.
	float reach_d = shape == 2 ? local_xz.y : length(local_xz);
	// Inside the area, border included.
	float inside = 1.0 - smoothstep(radius, radius + edge_softness, r);

	float border = band(r, radius - border_width, radius);
	float outline = band(r, radius, radius + outline_width)
			+ band(r, radius - border_width - outline_width, radius - border_width);

	// Stripes along world Z, so they do not swim when the camera moves. The game camera looks
	// down -X -Z (CameraRig), where they read as a diagonal hazard hatch.
	float stripe = fract(local_xz.x / hatch_spacing);
	float hatch = 1.0 - smoothstep(hatch_width, hatch_width + edge_softness * 2.0, stripe);

	float front = shape == 0 ? mix(hole, radius, progress) : progress * radius;
	float filled = 1.0 - smoothstep(front, front + edge_softness, reach_d);

	// Arc swept clockwise from the top of the screen as the wind-up runs. Screen up on the
	// ground is (-X, -Z) and screen right is (+X, -Z) for the game camera.
	float up = -(local_xz.x + local_xz.y) * 0.7071;
	float right = (local_xz.x - local_xz.y) * 0.7071;
	float angle = fract(atan(right, up) / 6.2831853 + 1.0);
	float arc_outer = radius - border_width - outline_width - arc_gap;
	float arc = band(r, arc_outer - arc_width, arc_outer) * step(angle, progress) * (shape == 0 ? 1.0 : 0.0);

	vec3 color = danger_color.rgb;
	float alpha = inside * max(base_alpha, filled * fill_alpha);
	// Dark stripes, so they still show once the red fill has covered the area.
	float stripes = inside * (1.0 - border) * hatch;
	color = mix(color, outline_color.rgb, stripes * hatch_darken);
	alpha = max(alpha, stripes * hatch_alpha);
	alpha = max(alpha, border * danger_color.a);
	color = mix(color, danger_color.rgb, border);
	// The dark outline keeps the edge readable on light floors and over other red.
	color = mix(color, outline_color.rgb, clamp(outline, 0.0, 1.0));
	alpha = max(alpha, outline * outline_color.a);
	color = mix(color, arc_color.rgb, arc);
	alpha = max(alpha, arc * arc_color.a);
	float call = last_call * last_call_boost;
	color = mix(color, arc_color.rgb, border * call);
	alpha = max(alpha, inside * (alpha + call * 0.6));
	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 1.0) * fade;
}
